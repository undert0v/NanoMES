namespace NanoMES.Models
{
    public class MachineViewModel
    {
        public int MachineID { get; set; }
        public string SerialNumber { get; set; } = string.Empty;
        public string MachineName { get; set; } = string.Empty;
        public string Status { get; set; } = string.Empty;
        
        // These are populated if the machine is currently running a job
        public int? ExecutionID { get; set; }
        public string? OperatorName { get; set; }
        public DateTime? StartedAt { get; set; }
    }
}