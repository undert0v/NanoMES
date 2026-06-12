using Microsoft.AspNetCore.Mvc;
using NanoMES.Repositories;
using NanoMES.Models;
using System.Data;

namespace NanoMES.Controllers
{
    public class PersonnelController : Controller
    {
        private readonly PersonnelRepository _personnelRepository;

        // Dependency Injection ile Repository'i içeri alıyoruz
        public PersonnelController(PersonnelRepository personnelRepository)
        {
            _personnelRepository = personnelRepository;
        }

        // GET: Personnel (Personel Listesini Görüntüleme)
        public async Task<IActionResult> Index()
        {
            DataTable dt = await _personnelRepository.GetActivePersonnelAsync();
            List<PersonnelViewModel> personnelList = new List<PersonnelViewModel>();

            // Veritabanından gelen DataTable'ı ViewModel listesine dönüştürüyoruz
            foreach (DataRow row in dt.Rows)
            {
                personnelList.Add(new PersonnelViewModel
                {
                    PersonnelID = Convert.ToInt32(row["PersonnelID"]),
                    FirstName = row["FirstName"].ToString() ?? string.Empty,
                    LastName = row["LastName"].ToString() ?? string.Empty,
                    Email = row["Email"].ToString() ?? string.Empty,
                    Role = row["Role"].ToString() ?? string.Empty,
                    BadgeNumber = row["SubTypeIdentifier"] != DBNull.Value ? row["SubTypeIdentifier"].ToString() : null,
                    DepartmentName = row["DepartmentName"] != DBNull.Value ? row["DepartmentName"].ToString() : null
                });
            }

            return View(personnelList);
        }

        // GET: Personnel/CreateOperator (Operatör Ekleme Sayfasını Açma)
        public IActionResult CreateOperator()
        {
            // Rol Kontrolü: Yalnızca 'Manager' rolüne sahip kullanıcılar operatör ekleyebilir
            if (HttpContext.Session.GetString("UserRole") != "Manager")
            {
                TempData["Error"] = "Bu işlem için Yönetici (Manager) yetkisine sahip olmalısınız.";
                return RedirectToAction("Index", "Home");
            }
            
            return View();
        }

        // POST: Personnel/CreateOperator (Operatör Ekleme Formunu Gönderme)
        [HttpPost]
        public async Task<IActionResult> CreateOperator(string firstName, string lastName, string email, string phone, string badgeNumber, int shiftId)
        {
            // Güvenlik: POST işleminde de rol kontrolünü tekrar yapıyoruz
            if (HttpContext.Session.GetString("UserRole") != "Manager")
            {
                return Unauthorized();
            }

            try
            {
                // Phase 2'de tasarladığınız 2 adımlı TPT ekleme işlemini çağırıyoruz
                await _personnelRepository.CreateOperatorAsync(firstName, lastName, email, phone, badgeNumber, shiftId);
                TempData["Success"] = "Operatör başarıyla sisteme eklendi.";
                return RedirectToAction(nameof(Index));
            }
            catch (Exception ex)
            {
                // Herhangi bir SQL hatasını yakalayıp ekranda gösteriyoruz (NFR-09 uyumluluğu)
                TempData["Error"] = "Operatör eklenirken bir hata oluştu: " + ex.Message;
                return View();
            }
        }
    }
}