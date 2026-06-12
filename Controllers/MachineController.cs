using Microsoft.AspNetCore.Mvc;
using NanoMES.Repositories;
using NanoMES.Models;
using System.Data;

namespace NanoMES.Controllers
{
    public class MachineController : Controller
    {
        private readonly MachineRepository _machineRepository;

        // Dependency Injection
        public MachineController(MachineRepository machineRepository)
        {
            _machineRepository = machineRepository;
        }

        // GET: Machine (Canlı Makine Panosu - vw_LiveMachineDashboard)
        public async Task<IActionResult> Index()
        {
            DataTable dt = await _machineRepository.GetLiveMachineDashboardAsync();
            List<MachineViewModel> machineList = new List<MachineViewModel>();

            foreach (DataRow row in dt.Rows)
            {
                machineList.Add(new MachineViewModel
                {
                    MachineID = Convert.ToInt32(row["MachineID"]),
                    SerialNumber = row["SerialNumber"].ToString() ?? string.Empty,
                    MachineName = row["MachineName"].ToString() ?? string.Empty,
                    Status = row["Status"].ToString() ?? string.Empty,
                    // Eğer makine çalışıyorsa operatör ve iş bilgilerini al (LEFT JOIN mantığı)
                    OperatorName = row.Table.Columns.Contains("OperatorName") && row["OperatorName"] != DBNull.Value ? row["OperatorName"].ToString() : null,
                    ExecutionID = row.Table.Columns.Contains("ExecutionID") && row["ExecutionID"] != DBNull.Value ? Convert.ToInt32(row["ExecutionID"]) : null,
                    StartedAt = row.Table.Columns.Contains("StartedAt") && row["StartedAt"] != DBNull.Value ? Convert.ToDateTime(row["StartedAt"]) : null
                });
            }

            return View(machineList);
        }

        // GET: Machine/IdleAnalysis (LEFT OUTER JOIN Gösterimi - Q1)
        public async Task<IActionResult> IdleAnalysis()
        {
            // Hocanızın görmek istediği özel LEFT OUTER JOIN analizini çalıştırıyoruz
            DataTable dt = await _machineRepository.GetIdleMachinesAnalysisAsync();
            List<MachineViewModel> idleList = new List<MachineViewModel>();

            foreach (DataRow row in dt.Rows)
            {
                idleList.Add(new MachineViewModel
                {
                    MachineID = Convert.ToInt32(row["MachineID"]),
                    SerialNumber = row["SerialNumber"].ToString() ?? string.Empty,
                    MachineName = row["MachineName"].ToString() ?? string.Empty,
                    Status = row["Status"].ToString() ?? string.Empty,
                    ExecutionID = row["ExecutionID"] != DBNull.Value ? Convert.ToInt32(row["ExecutionID"]) : null,
                    StartedAt = row["StartedAt"] != DBNull.Value ? Convert.ToDateTime(row["StartedAt"]) : null
                });
            }

            return View(idleList);
        }
    }
}