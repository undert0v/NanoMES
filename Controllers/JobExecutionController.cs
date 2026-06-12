using Microsoft.AspNetCore.Mvc;
using NanoMES.Repositories;
using NanoMES.Models;
using System.Data;

namespace NanoMES.Controllers
{
    public class JobExecutionController : Controller
    {
        private readonly JobExecutionRepository _jobExecutionRepository;

        // Dependency Injection
        public JobExecutionController(JobExecutionRepository jobExecutionRepository)
        {
            _jobExecutionRepository = jobExecutionRepository;
        }

        // GET: JobExecution/Terminal (Operatör Terminali Arayüzü)
        public IActionResult Terminal()
        {
            // Sadece Operatörler bu terminale erişebilir
            if (HttpContext.Session.GetString("UserRole") != "Operator")
            {
                TempData["Error"] = "Bu ekrana erişim izniniz yok. Sadece Operatörler girebilir.";
                return RedirectToAction("Index", "Home");
            }
            
            // Not: Gerçek uygulamada burada operatöre atanmış işleri view'a göndeririz.
            return View();
        }

        // POST: JobExecution/Claim (TX-1: İş Talep Etme - SERIALIZABLE & HOLDLOCK test edilir)
        [HttpPost]
        public async Task<IActionResult> ClaimJob(int jobTicketId, int machineId)
        {
            if (HttpContext.Session.GetString("UserRole") != "Operator") return Unauthorized();

            // Giriş yapan kullanıcının ID'sini session'dan alıyoruz (Test için varsayılan 1 veya 2 verilebilir)
            int operatorId = HttpContext.Session.GetInt32("PersonnelID") ?? 1;

            // Phase 4'teki TX-1 işlemini çağırıyoruz
            var result = await _jobExecutionRepository.ClaimJobAsync(jobTicketId, operatorId, machineId);

            // NFR-09: SQL'den gelen CATCH blok mesajını uygulamayı çökertmeden ekrana yansıtıyoruz
            if (result.Result == "SUCCESS")
                TempData["Success"] = result.Message;
            else
                TempData["Error"] = result.Message;

            return RedirectToAction(nameof(Terminal));
        }

        // POST: JobExecution/Start (TX-2: İşi Başlatma - ROWLOCK & UPDLOCK test edilir)
        [HttpPost]
        public async Task<IActionResult> StartJob(int executionId)
        {
            if (HttpContext.Session.GetString("UserRole") != "Operator") return Unauthorized();

            int operatorId = HttpContext.Session.GetInt32("PersonnelID") ?? 1;

            var result = await _jobExecutionRepository.StartJobAsync(executionId, operatorId);

            if (result.Result == "SUCCESS")
                TempData["Success"] = result.Message;
            else
                TempData["Error"] = result.Message;

            return RedirectToAction(nameof(Terminal));
        }

        // POST: JobExecution/Complete (TX-3: İşi Bitirme - Optimistic Concurrency test edilir)
        [HttpPost]
        public async Task<IActionResult> CompleteJob(int executionId, string notes, DateTime expectedStartedAt)
        {
            if (HttpContext.Session.GetString("UserRole") != "Operator") return Unauthorized();

            int operatorId = HttpContext.Session.GetInt32("PersonnelID") ?? 1;

            // expectedStartedAt, C# arayüzünün ilk yüklendiğinde okuduğu StartedAt zamanıdır. 
            // Veritabanındaki ile uyuşmazsa işlem reddedilir.
            var result = await _jobExecutionRepository.CompleteJobAsync(executionId, operatorId, notes, expectedStartedAt);

            if (result.Result == "SUCCESS")
                TempData["Success"] = result.Message;
            else
                TempData["Error"] = result.Message;

            return RedirectToAction(nameof(Terminal));
        }
    }
}