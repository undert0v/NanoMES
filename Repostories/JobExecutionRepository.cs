using Microsoft.Data.SqlClient;
using System.Data;

namespace NanoMES.Repositories
{
    // A helper class to capture the output of your SQL BEGIN TRY/CATCH blocks
    public class ExecutionResult
    {
        public string Result { get; set; } = string.Empty;
        public string Message { get; set; } = string.Empty;
        public int ErrorCode { get; set; }
    }

    public class JobExecutionRepository
    {
        private readonly DbConnectionFactory _connectionFactory;

        public JobExecutionRepository(DbConnectionFactory connectionFactory)
        {
            _connectionFactory = connectionFactory;
        }

        // TX-1: Claim a Job Ticket (Uses SERIALIZABLE and HOLDLOCK)
        public async Task<ExecutionResult> ClaimJobAsync(int jobTicketId, int operatorId, int machineId)
        {
            using (SqlConnection connection = (SqlConnection)_connectionFactory.CreateConnection())
            {
                // We embed your textbook-quality Phase 4 SQL directly
                string query = @"
                    BEGIN TRY
                        BEGIN TRANSACTION ClaimJob;
                        
                        -- Your Phase 4 Isolation and Locking logic
                        SET TRANSACTION ISOLATION LEVEL SERIALIZABLE;

                        DECLARE @CurrentTicketStatus VARCHAR(20);
                        SELECT @CurrentTicketStatus = Status 
                        FROM JobTicket WITH (HOLDLOCK) 
                        WHERE JobTicketID = @JobTicketID;

                        IF @CurrentTicketStatus <> 'Pending'
                        BEGIN
                            RAISERROR('CLAIM FAILED: This job was just claimed by another operator.', 16, 1);
                        END;

                        -- Insert the execution (Triggers validate license)
                        INSERT INTO JobExecution (JobTicketID, OperatorID, MachineID, ClaimedAt)
                        VALUES (@JobTicketID, @OperatorID, @MachineID, GETDATE());

                        -- Update the ticket status
                        UPDATE JobTicket SET Status = 'Claimed' WHERE JobTicketID = @JobTicketID;

                        COMMIT TRANSACTION ClaimJob;
                        SELECT 'SUCCESS' AS Result, 'Job claimed successfully.' AS Message, 0 AS ErrorCode;
                    END TRY
                    BEGIN CATCH
                        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION ClaimJob;
                        SELECT 'ERROR' AS Result, ERROR_MESSAGE() AS Message, ERROR_NUMBER() AS ErrorCode;
                    END CATCH;";

                using (SqlCommand command = new SqlCommand(query, connection))
                {
                    command.Parameters.AddWithValue("@JobTicketID", jobTicketId);
                    command.Parameters.AddWithValue("@OperatorID", operatorId);
                    command.Parameters.AddWithValue("@MachineID", machineId);

                    await connection.OpenAsync();
                    return await ReadExecutionResultAsync(command);
                }
            }
        }

        // TX-2: Start a Job (Uses ROWLOCK and UPDLOCK)
        public async Task<ExecutionResult> StartJobAsync(int executionId, int operatorId)
        {
            using (SqlConnection connection = (SqlConnection)_connectionFactory.CreateConnection())
            {
                string query = @"
                    BEGIN TRY
                        BEGIN TRANSACTION StartJob;

                        DECLARE @ExecOperatorID INT;
                        DECLARE @StartedAt DATETIME2;

                        -- Targeted lock
                        SELECT @ExecOperatorID = OperatorID, @StartedAt = StartedAt
                        FROM JobExecution WITH (UPDLOCK, ROWLOCK)
                        WHERE ExecutionID = @ExecutionID;

                        IF @ExecOperatorID <> @OperatorID
                            RAISERROR('START FAILED: This execution record belongs to a different operator.', 16, 1);
                        IF @StartedAt IS NOT NULL
                            RAISERROR('START FAILED: This job has already been started.', 16, 1);

                        UPDATE JobExecution SET StartedAt = GETDATE() WHERE ExecutionID = @ExecutionID;

                        COMMIT TRANSACTION StartJob;
                        SELECT 'SUCCESS' AS Result, 'Job started successfully. Machine is now Running.' AS Message, 0 AS ErrorCode;
                    END TRY
                    BEGIN CATCH
                        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION StartJob;
                        SELECT 'ERROR' AS Result, ERROR_MESSAGE() AS Message, ERROR_NUMBER() AS ErrorCode;
                    END CATCH;";

                using (SqlCommand command = new SqlCommand(query, connection))
                {
                    command.Parameters.AddWithValue("@ExecutionID", executionId);
                    command.Parameters.AddWithValue("@OperatorID", operatorId);

                    await connection.OpenAsync();
                    return await ReadExecutionResultAsync(command);
                }
            }
        }

        // TX-3: Complete a Job (Uses Optimistic Concurrency Check)
        public async Task<ExecutionResult> CompleteJobAsync(int executionId, int operatorId, string notes, DateTime expectedStartedAt)
        {
            using (SqlConnection connection = (SqlConnection)_connectionFactory.CreateConnection())
            {
                string query = @"
                    BEGIN TRY
                        BEGIN TRANSACTION CompleteJob;

                        DECLARE @ActualStartedAt DATETIME2;
                        SELECT @ActualStartedAt = StartedAt FROM JobExecution WHERE ExecutionID = @ExecutionID;

                        -- Optimistic Concurrency Tripwire
                        IF @ActualStartedAt <> @ExpectedStartedAt
                            RAISERROR('COMPLETE FAILED: Concurrency conflict detected. The execution record was modified by another process.', 16, 1);

                        UPDATE JobExecution 
                        SET CompletedAt = GETDATE(), Notes = @Notes 
                        WHERE ExecutionID = @ExecutionID;

                        COMMIT TRANSACTION CompleteJob;
                        SELECT 'SUCCESS' AS Result, 'Job completed successfully. Machine released to Idle.' AS Message, 0 AS ErrorCode;
                    END TRY
                    BEGIN CATCH
                        IF @@TRANCOUNT > 0 ROLLBACK TRANSACTION CompleteJob;
                        SELECT 'ERROR' AS Result, ERROR_MESSAGE() AS Message, ERROR_NUMBER() AS ErrorCode;
                    END CATCH;";

                using (SqlCommand command = new SqlCommand(query, connection))
                {
                    command.Parameters.AddWithValue("@ExecutionID", executionId);
                    command.Parameters.AddWithValue("@OperatorID", operatorId);
                    command.Parameters.AddWithValue("@Notes", (object)notes ?? DBNull.Value);
                    command.Parameters.AddWithValue("@ExpectedStartedAt", expectedStartedAt);

                    await connection.OpenAsync();
                    return await ReadExecutionResultAsync(command);
                }
            }
        }

        // Helper method to parse the SQL TRY/CATCH results
        private async Task<ExecutionResult> ReadExecutionResultAsync(SqlCommand command)
        {
            ExecutionResult result = new ExecutionResult();
            using (SqlDataReader reader = await command.ExecuteReaderAsync())
            {
                if (await reader.ReadAsync())
                {
                    result.Result = reader["Result"].ToString();
                    result.Message = reader["Message"].ToString();
                    result.ErrorCode = Convert.ToInt32(reader["ErrorCode"]);
                }
            }
            return result;
        }
    }
}