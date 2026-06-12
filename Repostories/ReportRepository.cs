using Microsoft.Data.SqlClient;
using System.Data;

namespace NanoMES.Repositories
{
    public class ReportRepository
    {
        private readonly DbConnectionFactory _connectionFactory;

        public ReportRepository(DbConnectionFactory connectionFactory)
        {
            _connectionFactory = connectionFactory;
        }

        // 1. Reads from the Phase 3 View (vw_ShiftEndReport)
        public async Task<DataTable> GetShiftEndReportAsync()
        {
            DataTable dataTable = new DataTable();

            using (SqlConnection connection = (SqlConnection)_connectionFactory.CreateConnection())
            {
                string query = "SELECT * FROM vw_ShiftEndReport ORDER BY CompletedAt DESC;";
                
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

        // 2. Executes the Phase 3 Outer Join Q3 (FULL OUTER JOIN)
        public async Task<DataTable> GetShiftGapAnalysisAsync()
        {
            DataTable dataTable = new DataTable();

            using (SqlConnection connection = (SqlConnection)_connectionFactory.CreateConnection())
            {
                // Q3: FULL OUTER JOIN - Shift gap analysis showing operators with no jobs, and orphaned executions
                string query = @"
                    SELECT 
                        o.PersonnelID,
                        o.BadgeNumber,
                        je.ExecutionID,
                        je.JobTicketID,
                        je.StartedAt,
                        je.CompletedAt,
                        CASE 
                            WHEN je.ExecutionID IS NULL THEN 'NO JOBS THIS SHIFT'
                            WHEN je.CompletedAt IS NULL THEN 'JOB IN PROGRESS'
                            ELSE 'COMPLETED'
                        END AS ExecutionStatus,
                        CASE 
                            WHEN o.PersonnelID IS NULL THEN 'ORPHANED EXECUTION'
                            ELSE 'VALID'
                        END AS DataIntegrityFlag
                    FROM Operator o
                    FULL OUTER JOIN JobExecution je ON o.PersonnelID = je.OperatorID
                    ORDER BY o.PersonnelID, je.StartedAt;";
                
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
    }
}