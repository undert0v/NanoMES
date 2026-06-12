namespace NanoMES.Models
{
    public class PersonnelViewModel
    {
        public int PersonnelID { get; set; }
        public string FirstName { get; set; } = string.Empty;
        public string LastName { get; set; } = string.Empty;
        public string Email { get; set; } = string.Empty;
        public string Role { get; set; } = string.Empty;
        
        // Sub-type attributes (Nullable because Managers don't have badges, and Operators don't have Departments)
        public string? BadgeNumber { get; set; }
        public string? DepartmentName { get; set; }
    }
}