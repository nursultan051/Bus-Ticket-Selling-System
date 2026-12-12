using System.Diagnostics;
using Bus_ticket_selling_system.Data;
using Bus_ticket_selling_system.Models;
using Microsoft.AspNetCore.Mvc;

namespace Bus_ticket_selling_system.Controllers;

public class HomeController : BaseController
{
    public HomeController(Db db) : base(db) { }

    public async Task<IActionResult> Index()
    {
        var vm = new SeferAramaViewModel { Tarih = DateTime.Today };
        try
        {
            vm.Sehirler = (await _db.QueryAsync<string>("SELECT city_name FROM city ORDER BY city_name")).ToList();
        }
        catch (Exception ex)
        {
            ViewBag.DbHata = Db.HataMesaji(ex);
        }
        return View(vm);
    }

    public IActionResult Privacy() => View();

    [ResponseCache(Duration = 0, Location = ResponseCacheLocation.None, NoStore = true)]
    public IActionResult Error()
    {
        return View(new ErrorViewModel { RequestId = Activity.Current?.Id ?? HttpContext.TraceIdentifier });
    }
}
