namespace NanoMES.Models
{
    public class JobExecutionViewModel
    {
        public int? ExecutionID { get; set; }
        public int? JobTicketID { get; set; }
        public int? PersonnelID { get; set; }
        
        public string BadgeNumber { get; set; } = string.Empty;
        public string JobTitle { get; set; } = string.Empty;
        
        public DateTime? ClaimedAt { get; set; }
        public DateTime? StartedAt { get; set; }
        public DateTime? CompletedAt { get; set; }
        
        // These capture the custom logic from your Phase 3 FULL OUTER JOIN
        public string? ExecutionStatus { get; set; }
        public string? DataIntegrityFlag { get; set; }
    }
}
