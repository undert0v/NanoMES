using NanoMES.Repositories;

var builder = WebApplication.CreateBuilder(args);

// MVC (Model-View-Controller) servisini ekle
builder.Services.AddControllersWithViews();

// 1. SESSION (Oturum) SERVİSİNİ AKTİF ET (Hatamızı çözen kısım burası)
builder.Services.AddSession(options =>
{
    options.IdleTimeout = TimeSpan.FromMinutes(30);
    options.Cookie.HttpOnly = true;
    options.Cookie.IsEssential = true;
});

builder.Services.AddHttpContextAccessor();

// 2. DEPENDENCY INJECTION (Repository'lerimizi sisteme tanıtıyoruz)
builder.Services.AddScoped<DbConnectionFactory>();
builder.Services.AddScoped<PersonnelRepository>();
builder.Services.AddScoped<MachineRepository>();
builder.Services.AddScoped<JobTicketRepository>();
builder.Services.AddScoped<JobExecutionRepository>();
builder.Services.AddScoped<ReportRepository>();

var app = builder.Build();

if (!app.Environment.IsDevelopment())
{
    app.UseExceptionHandler("/Home/Error");
}

app.UseStaticFiles();

app.UseRouting();

app.UseAuthorization();

// 3. SESSION KULLANIMINI BAŞLAT (UseRouting'den sonra, MapControllerRoute'dan önce olmalı)
app.UseSession();

app.MapControllerRoute(
    name: "default",
    pattern: "{controller=Home}/{action=Index}/{id?}");

app.Run();