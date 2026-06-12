using Microsoft.AspNetCore.Mvc;
using NanoMES.Repositories;
using NanoMES.Models;
using System.Data;

namespace NanoMES.Controllers
{
    public class JobTicketController : Controller
    {
        private readonly JobTicketRepository _jobTicketRepository;

        // Dependency Injection
        public JobTicketController(JobTicketRepository jobTicketRepository)
        {
            _jobTicketRepository = jobTicketRepository;
        }

        // GET: JobTicket (Sadece Bekleyen İşleri Gösterir - vw_PendingJobTickets)
        public async Task<IActionResult> Index()
        {
            DataTable dt = await _jobTicketRepository.GetPendingJobTicketsAsync();
            List<JobTicketViewModel> ticketList = new List<JobTicketViewModel>();

            foreach (DataRow row in dt.Rows)
            {
                ticketList.Add(new JobTicketViewModel
                {
                    JobTicketID = Convert.ToInt32(row["JobTicketID"]),
                    Title = row["Title"].ToString() ?? string.Empty,
                    Status = row["Status"].ToString() ?? string.Empty,
                    RequiredMachineType = row.Table.Columns.Contains("RequiredMachineType") && row["RequiredMachineType"] != DBNull.Value ? row["RequiredMachineType"].ToString() : string.Empty,
                    EstimatedDuration = Convert.ToInt32(row["EstimatedDuration"]),
                    CreatedAt = Convert.ToDateTime(row["CreatedAt"])
                });
            }

            return View(ticketList);
        }

        // GET: JobTicket/AllStatus (RIGHT OUTER JOIN Gösterimi - Q2)
        public async Task<IActionResult> AllStatus()
        {
            DataTable dt = await _jobTicketRepository.GetAllJobTicketsStatusAsync();
            List<JobTicketViewModel> allTicketsList = new List<JobTicketViewModel>();

            foreach (DataRow row in dt.Rows)
            {
                allTicketsList.Add(new JobTicketViewModel
                {
                    JobTicketID = Convert.ToInt32(row["JobTicketID"]),
                    Title = row["Title"].ToString() ?? string.Empty,
                    Status = row["TicketStatus"].ToString() ?? string.Empty,
                    ExecutionID = row["ExecutionID"] != DBNull.Value ? Convert.ToInt32(row["ExecutionID"]) : null,
                    StartedAt = row["StartedAt"] != DBNull.Value ? Convert.ToDateTime(row["StartedAt"]) : null,
                    CompletedAt = row["CompletedAt"] != DBNull.Value ? Convert.ToDateTime(row["CompletedAt"]) : null
                });
            }

            return View(allTicketsList);
        }

        // GET: JobTicket/Create
        public async Task<IActionResult> Create()
        {
            if (HttpContext.Session.GetString("UserRole") != "Manager")
            {
                TempData["Error"] = "İş talebi oluşturmak için Yönetici yetkisine sahip olmalısınız.";
                return RedirectToAction(nameof(Index));
            }

            // Load machine types for the dropdown
            DataTable machineTypesDt = await _jobTicketRepository.GetMachineTypesAsync();
            var machineTypes = new List<(int Id, string Name)>();
            foreach (DataRow row in machineTypesDt.Rows)
                machineTypes.Add((Convert.ToInt32(row["MachineTypeID"]), row["TypeName"].ToString()!));

            ViewBag.MachineTypes = machineTypes;
            return View();
        }

        // POST: JobTicket/Create
        [HttpPost]
        public async Task<IActionResult> Create(string title, string? description, int requiredMachineTypeId, int estimatedDuration)
        {
            if (HttpContext.Session.GetString("UserRole") != "Manager")
                return Unauthorized();

            // Session'dan oturum açan Manager'ın PersonnelID'sini al
            // Varsayılan olarak 1 (Kemal Arslan) — gerçek uygulamada login'den gelir
            int managerPersonnelId = HttpContext.Session.GetInt32("PersonnelID") ?? 1;

            try
            {
                int newId = await _jobTicketRepository.CreateJobTicketAsync(
                    title, description, requiredMachineTypeId, managerPersonnelId, estimatedDuration);
                TempData["Success"] = $"İş talebi #{newId} başarıyla oluşturuldu!";
                return RedirectToAction(nameof(Index));
            }
            catch (Exception ex)
            {
                TempData["Error"] = "İş talebi oluşturulurken hata: " + ex.Message;
                return RedirectToAction(nameof(Create));
            }
        }
    }
}