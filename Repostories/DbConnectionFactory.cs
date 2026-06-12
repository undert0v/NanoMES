using Microsoft.Data.SqlClient;
using System.Data;

namespace NanoMES.Repositories
{
    public class DbConnectionFactory
    {
        private readonly IConfiguration _configuration;
        private readonly IHttpContextAccessor _httpContextAccessor;

        public DbConnectionFactory(IConfiguration configuration, IHttpContextAccessor httpContextAccessor)
        {
            _configuration = configuration;
            _httpContextAccessor = httpContextAccessor;
        }

        public IDbConnection CreateConnection()
        {
            // Default to Operator for safety (Principle of Least Privilege)
            string role = _httpContextAccessor.HttpContext?.Session?.GetString("UserRole") ?? "Operator";
            
            string connectionString = role == "Manager" 
                ? _configuration.GetConnectionString("ManagerConnection") 
                : _configuration.GetConnectionString("OperatorConnection");

            return new SqlConnection(connectionString);
        }
    }
}