/// Синхронный holder выбранного тенанта: TenantController пишет slug,
/// ApiClient читает его и проставляет `X-Tenant-Slug` на всех запросах
/// (tenant-роуты backend без заголовка → 404).
class TenantContext {
  String? slug;
}
