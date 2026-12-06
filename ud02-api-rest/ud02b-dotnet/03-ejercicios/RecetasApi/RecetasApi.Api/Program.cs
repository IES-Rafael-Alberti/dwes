using RecetasApi.Api.Infrastructure;
using Microsoft.EntityFrameworkCore;

var builder = WebApplication.CreateBuilder(args);

builder.Services.AddControllers();

// Swagger (OpenAPI) + UI
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen();

// Registrar el repositorio en DI (Program.cs)
//builder.Services.AddSingleton<IRecetasRepository, InMemoryRecetasRepository>();

// Cambiar el registro del repositorio a
builder.Services.AddScoped<IRecetasRepository, EfRecetasRepository>();


// Registrar EF (EntityFramework) en Program.cs
builder.Services.AddDbContext<RecetasDbContext>(opt =>
    opt.UseSqlite(builder.Configuration.GetConnectionString("RecetasDb")));

var app = builder.Build();

// Crear o actualizar el esquema de la base de datos al arrancar.
// Así el proyecto funciona tras clonarlo sin ejecutar migraciones a mano.
using (var scope = app.Services.CreateScope())
{
    var db = scope.ServiceProvider.GetRequiredService<RecetasDbContext>();
    await db.Database.MigrateAsync();
}


if (app.Environment.IsDevelopment())
{
    app.UseSwagger();
    app.UseSwaggerUI(); // /swagger
}

app.UseHttpsRedirection();

app.UseAuthorization();

app.MapControllers();

app.Run();
