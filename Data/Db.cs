using Dapper;
using Npgsql;

namespace Bus_ticket_selling_system.Data;

/// <summary>
/// PostgreSQL bağlantısı ve Dapper yardımcıları.
/// Procedure/fonksiyon çağrıları bu sınıf üzerinden yapılır.
/// </summary>
public class Db
{
    private readonly string _connStr;

    public Db(IConfiguration config)
    {
        _connStr = config.GetConnectionString("Default")
            ?? throw new InvalidOperationException("appsettings.json içinde ConnectionStrings:Default bulunamadı.");
    }

    private NpgsqlConnection Open() => new NpgsqlConnection(_connStr);

    public async Task<IEnumerable<T>> QueryAsync<T>(string sql, object? param = null)
    {
        await using var conn = Open();
        return await conn.QueryAsync<T>(sql, param);
    }

    public async Task<T?> QueryFirstOrDefaultAsync<T>(string sql, object? param = null)
    {
        await using var conn = Open();
        return await conn.QueryFirstOrDefaultAsync<T>(sql, param);
    }

    public async Task<T?> ExecuteScalarAsync<T>(string sql, object? param = null)
    {
        await using var conn = Open();
        return await conn.ExecuteScalarAsync<T>(sql, param);
    }

    public async Task<int> ExecuteAsync(string sql, object? param = null)
    {
        await using var conn = Open();
        return await conn.ExecuteAsync(sql, param);
    }

    /// <summary>
    /// Veritabanından gelen hatayı kullanıcıya gösterilecek metne çevirir.
    /// RAISE EXCEPTION ile yazdığımız mesajlar olduğu gibi gösterilir.
    /// </summary>
    public static string HataMesaji(Exception ex)
    {
        return ex switch
        {
            PostgresException pe when pe.SqlState == "P0001" => pe.MessageText,   // bizim RAISE EXCEPTION
            PostgresException pe when pe.SqlState == "23505" => "Bu kayıt zaten mevcut (tekrar eden değer).",
            PostgresException pe when pe.SqlState == "23503" => "Bu kayıt başka kayıtlarla ilişkili olduğu için işlem yapılamadı.",
            PostgresException pe when pe.SqlState == "23514" => "Girilen değer kuralları sağlamıyor: " + pe.MessageText,
            PostgresException pe => "Veritabanı hatası: " + pe.MessageText,
            NpgsqlException => "Veritabanına bağlanılamadı. PostgreSQL çalışıyor mu ve appsettings.json'daki bağlantı bilgileri doğru mu?",
            _ => "Beklenmeyen bir hata oluştu: " + ex.Message
        };
    }
}
