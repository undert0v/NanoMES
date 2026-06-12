namespace NanoMES.Models
{
    public class JobTicketViewModel
    {
        public int JobTicketID { get; set; }
        public string Title { get; set; } = string.Empty;
        public string Status { get; set; } = string.Empty;
        public string RequiredMachineType { get; set; } = string.Empty;
        public int EstimatedDuration { get; set; }
        public DateTime CreatedAt { get; set; }
        
        // Joined execution data for tracking
        public int? ExecutionID { get; set; }
        public DateTime? StartedAt { get; set; }
        public DateTime? CompletedAt { get; set; }
    }
}