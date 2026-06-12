using Microsoft.Data.SqlClient;
using System.Data;

namespace NanoMES.Repositories
{
    public class MachineRepository
    {
        private readonly DbConnectionFactory _connectionFactory;

        public MachineRepository(DbConnectionFactory connectionFactory)
        {
            _connectionFactory = connectionFactory;
        }

        // 1. Reads from the Phase 3 View (vw_LiveMachineDashboard)
        public async Task<DataTable> GetLiveMachineDashboardAsync()
        {
            DataTable dataTable = new DataTable();

            using (SqlConnection connection = (SqlConnection)_connectionFactory.CreateConnection())
            {
                string query = "SELECT * FROM vw_LiveMachineDashboard ORDER BY DepartmentName, MachineName;";
                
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

        // 2. Executes the Phase 3 Outer Join Q1 (LEFT OUTER JOIN)
        public async Task<DataTable> GetIdleMachinesAnalysisAsync()
        {
            DataTable dataTable = new DataTable();

            using (SqlConnection connection = (SqlConnection)_connectionFactory.CreateConnection())
            {
                // Q1: LEFT OUTER JOIN - Identifies idle assets by returning all machines
                string query = @"
                    SELECT 
                        m.MachineID, 
                        m.SerialNumber,
                        m.MachineName, 
                        m.Status, 
                        je.ExecutionID, 
                        je.StartedAt
                    FROM Machine m
                    LEFT OUTER JOIN JobExecution je ON m.MachineID = je.MachineID AND je.CompletedAt IS NULL
                    ORDER BY m.Status, m.MachineName;";
                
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