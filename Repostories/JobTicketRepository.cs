using Microsoft.Data.SqlClient;
using System.Data;

namespace NanoMES.Repositories
{
    public class JobTicketRepository
    {
        private readonly DbConnectionFactory _connectionFactory;

        public JobTicketRepository(DbConnectionFactory connectionFactory)
        {
            _connectionFactory = connectionFactory;
        }

        // 1. Reads from the Phase 3 View (vw_PendingJobTickets)
        public async Task<DataTable> GetPendingJobTicketsAsync()
        {
            DataTable dataTable = new DataTable();

            using (SqlConnection connection = (SqlConnection)_connectionFactory.CreateConnection())
            {
                string query = "SELECT * FROM vw_PendingJobTickets ORDER BY CreatedAt DESC;";
                
                using (SqlCommand command = new SqlCommand(query, connection))
                {
                    await connection.OpenAsync();
                    using (SqlDataReader reader = await command.ExecuteReaderAsync())
                    {
                        dataTable.Load(reader);
                    }
                }
            }
            return dataTable;
        }

        // 2. Executes the Phase 3 Outer Join Q2 (RIGHT OUTER JOIN)
        public async Task<DataTable> GetAllJobTicketsStatusAsync()
        {
            DataTable dataTable = new DataTable();

            using (SqlConnection connection = (SqlConnection)_connectionFactory.CreateConnection())
            {
                string query = @"
                    SELECT 
                        jt.JobTicketID, 
                        jt.Title, 
                        jt.Status AS TicketStatus, 
                        je.ExecutionID, 
                        je.OperatorID, 
                        je.StartedAt, 
                        je.CompletedAt
                    FROM JobExecution je
                    RIGHT OUTER JOIN JobTicket jt ON je.JobTicketID = jt.JobTicketID
                    ORDER BY jt.CreatedAt DESC;";
                
                using (SqlCommand command = new SqlCommand(query, connection))
                {
                    await connection.OpenAsync();
                    using (SqlDataReader reader = await command.ExecuteReaderAsync())
                    {
                        dataTable.Load(reader);
                    }
                }
            }
            return dataTable;
        }

        // 3. Get all machine types for the Create form dropdown
        public async Task<DataTable> GetMachineTypesAsync()
        {
            DataTable dataTable = new DataTable();
            using (SqlConnection connection = (SqlConnection)_connectionFactory.CreateConnection())
            {
                string query = "SELECT MachineTypeID, TypeName FROM MachineType ORDER BY TypeName;";
                using (SqlCommand command = new SqlCommand(query, connection))
                {
                    await connection.OpenAsync();
                    using (SqlDataReader reader = await command.ExecuteReaderAsync())
                    {
                        dataTable.Load(reader);
                    }
                }
            }
            return dataTable;
        }

        // 4. Create a new Job Ticket (Manager only)
        public async Task<int> CreateJobTicketAsync(string title, string? description, int requiredMachineTypeId, int createdByManagerId, int estimatedDuration)
        {
            using (SqlConnection connection = (SqlConnection)_connectionFactory.CreateConnection())
            {
                string query = @"
                    INSERT INTO JobTicket 
                        (Title, Description, RequiredMachineTypeID, CreatedByManagerID, Status, CreatedAt, EstimatedDuration)
                    VALUES 
                        (@Title, @Description, @RequiredMachineTypeID, @CreatedByManagerID, 'Pending', GETDATE(), @EstimatedDuration);
                    SELECT SCOPE_IDENTITY();";

                using (SqlCommand command = new SqlCommand(query, connection))
                {
                    command.Parameters.AddWithValue("@Title", title);
                    command.Parameters.AddWithValue("@Description", (object?)description ?? DBNull.Value);
                    command.Parameters.AddWithValue("@RequiredMachineTypeID", requiredMachineTypeId);
                    command.Parameters.AddWithValue("@CreatedByManagerID", createdByManagerId);
                    command.Parameters.AddWithValue("@EstimatedDuration", estimatedDuration);

                    await connection.OpenAsync();
                    return Convert.ToInt32(await command.ExecuteScalarAsync());
                }
            }
        }
    }
}