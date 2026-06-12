using Microsoft.AspNetCore.Mvc;
using NanoMES.Repositories;
using NanoMES.Models;
using System.Data;

namespace NanoMES.Controllers
{
    public class ReportController : Controller
    {
        private readonly ReportRepository _reportRepository;

        // Dependency Injection
        public ReportController(ReportRepository reportRepository)
        {
            _reportRepository = reportRepository;
        }

        // GET: Report (Vardiya Sonu Raporu - vw_ShiftEndReport)
        public async Task<IActionResult> Index()
        {
            // Raporlara yalnızca Yöneticiler (Managers) erişebilir
            if (HttpContext.Session.GetString("UserRole") != "Manager")
            {
                TempData["Error"] = "Raporlama modülüne erişmek için Yönetici yetkisine sahip olmalısınız.";
                return RedirectToAction("Index", "Home");
            }

            DataTable dt = await _reportRepository.GetShiftEndReportAsync();
            List<JobExecutionViewModel> reportList = new List<JobExecutionViewModel>();

            foreach (DataRow row in dt.Rows)
            {
                reportList.Add(new JobExecutionViewModel
                {
                    ExecutionID = row.Table.Columns.Contains("ExecutionID") && row["ExecutionID"] != DBNull.Value ? Convert.ToInt32(row["ExecutionID"]) : null,
                    JobTicketID = row.Table.Columns.Contains("JobTicketID") && row["JobTicketID"] != DBNull.Value ? Convert.ToInt32(row["JobTicketID"]) : null,
                    BadgeNumber = row.Table.Columns.Contains("BadgeNumber") && row["BadgeNumber"] != DBNull.Value ? row["BadgeNumber"].ToString() : string.Empty,
                    JobTitle = row.Table.Columns.Contains("JobTitle") && row["JobTitle"] != DBNull.Value ? row["JobTitle"].ToString() : string.Empty,
                    StartedAt = row.Table.Columns.Contains("StartedAt") && row["StartedAt"] != DBNull.Value ? Convert.ToDateTime(row["StartedAt"]) : null,
                    CompletedAt = row.Table.Columns.Contains("CompletedAt") && row["CompletedAt"] != DBNull.Value ? Convert.ToDateTime(row["CompletedAt"]) : null
                });
            }

            return View(reportList);
        }

        // GET: Report/GapAnalysis (FULL OUTER JOIN Gösterimi - Q3)
        public async Task<IActionResult> GapAnalysis()
        {
            if (HttpContext.Session.GetString("UserRole") != "Manager")
            {
                return Unauthorized();
            }

            // Hocanızın görmek istediği FULL OUTER JOIN analizini çalıştırıyoruz
            DataTable dt = await _reportRepository.GetShiftGapAnalysisAsync();
            List<JobExecutionViewModel> gapList = new List<JobExecutionViewModel>();

            foreach (DataRow row in dt.Rows)
            {
                gapList.Add(new JobExecutionViewModel
                {
                    PersonnelID = row.Table.Columns.Contains("PersonnelID") && row["PersonnelID"] != DBNull.Value ? Convert.ToInt32(row["PersonnelID"]) : null,
                    BadgeNumber = row.Table.Columns.Contains("BadgeNumber") && row["BadgeNumber"] != DBNull.Value ? row["BadgeNumber"].ToString() : "YOK",
                    ExecutionID = row.Table.Columns.Contains("ExecutionID") && row["ExecutionID"] != DBNull.Value ? Convert.ToInt32(row["ExecutionID"]) : null,
                    JobTicketID = row.Table.Columns.Contains("JobTicketID") && row["JobTicketID"] != DBNull.Value ? Convert.ToInt32(row["JobTicketID"]) : null,
                    StartedAt = row.Table.Columns.Contains("StartedAt") && row["StartedAt"] != DBNull.Value ? Convert.ToDateTime(row["StartedAt"]) : null,
                    CompletedAt = row.Table.Columns.Contains("CompletedAt") && row["CompletedAt"] != DBNull.Value ? Convert.ToDateTime(row["CompletedAt"]) : null,
                    
                    // Phase 3'teki özel CASE WHEN bloklarının sonuçları
                    ExecutionStatus = row.Table.Columns.Contains("ExecutionStatus") && row["ExecutionStatus"] != DBNull.Value ? row["ExecutionStatus"].ToString() : string.Empty,
                    DataIntegrityFlag = row.Table.Columns.Contains("DataIntegrityFlag") && row["DataIntegrityFlag"] != DBNull.Value ? row["DataIntegrityFlag"].ToString() : string.Empty
                });
            }

            return View(gapList);
        }
    }
}