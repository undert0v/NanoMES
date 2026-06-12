using Microsoft.Data.SqlClient;
using System.Data;

namespace NanoMES.Repositories
{
    public class PersonnelRepository
    {
        private readonly DbConnectionFactory _connectionFactory;

        public PersonnelRepository(DbConnectionFactory connectionFactory)
        {
            _connectionFactory = connectionFactory;
        }

        // 1. Reads from the Phase 3 View
        public async Task<DataTable> GetActivePersonnelAsync()
        {
            DataTable dataTable = new DataTable();

            using (SqlConnection connection = (SqlConnection)_connectionFactory.CreateConnection())
            {
                string query = "SELECT * FROM vw_ActivePersonnel ORDER BY LastName, FirstName;";
                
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

        // 2. Executes the Phase 2 TPT Insert Pattern
        public async Task<int> CreateOperatorAsync(string firstName, string lastName, string email, string phone, string badgeNumber, int shiftId)
        {
            using (SqlConnection connection = (SqlConnection)_connectionFactory.CreateConnection())
            {
                await connection.OpenAsync();
                
                // Wrap the TPT insert in a transaction so we never get an orphaned base record
                using (SqlTransaction transaction = connection.BeginTransaction())
                {
                    try
                    {
                        // Step A: Insert into Base Table (Personnel)
                        string baseQuery = @"
                            INSERT INTO Personnel (FirstName, LastName, Email, PhoneNumber, HireDate, IsActive, Role)
                            VALUES (@FirstName, @LastName, @Email, @Phone, GETDATE(), 1, 'Operator');
                            SELECT SCOPE_IDENTITY();"; // Grab the new ID
                        
                        int newPersonnelId;
                        using (SqlCommand baseCmd = new SqlCommand(baseQuery, connection, transaction))
                        {
                            baseCmd.Parameters.AddWithValue("@FirstName", firstName);
                            baseCmd.Parameters.AddWithValue("@LastName", lastName);
                            baseCmd.Parameters.AddWithValue("@Email", email);
                            baseCmd.Parameters.AddWithValue("@Phone", (object)phone ?? DBNull.Value);
                            
                            newPersonnelId = Convert.ToInt32(await baseCmd.ExecuteScalarAsync());
                        }

                        // Step B: Insert into Sub-type Table (Operator)
                        string subQuery = @"
                            INSERT INTO Operator (PersonnelID, BadgeNumber, ShiftID)
                            VALUES (@PersonnelID, @BadgeNumber, @ShiftID);";
                            
                        using (SqlCommand subCmd = new SqlCommand(subQuery, connection, transaction))
                        {
                            subCmd.Parameters.AddWithValue("@PersonnelID", newPersonnelId);
                            subCmd.Parameters.AddWithValue("@BadgeNumber", badgeNumber);
                            subCmd.Parameters.AddWithValue("@ShiftID", shiftId);
                            
                            await subCmd.ExecuteNonQueryAsync();
                        }

                        transaction.Commit();
                        return newPersonnelId;
                    }
                    catch
                    {
                        transaction.Rollback();
                        throw; // Let the Controller handle the error (like a unique constraint violation on email)
                    }
                }
            }
        }
    }
}