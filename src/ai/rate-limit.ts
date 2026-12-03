/// Rate limiting diário por IP (filtro de abuso, spec 6/security/input-limits
/// e 13/6 "controles contra abuso").
///
/// Limitação conhecida e documentada (spec 7.5): em funções serverless o
/// estado fica na memória da instância — cada instância isolada conta as
/// próprias chamadas e o mapa é perdido em cold start. Para a v1 é aceitável
/// (bloqueia abuso grosseiro de um mesmo IP quente); uma versão distribuída
/// exigirá armazenamento compartilhado (ex.: Upstash Redis, free tier) e
/// NÃO deve ser contratada sem avaliar necessidade.

export interface DailyRateLimiter {
  isLimited(ip: string): boolean;
  registerHit(ip: string): void;
}

export function createDailyRateLimiter(maxPerDay: number): DailyRateLimiter {
  const hits = new Map<string, { day: string; count: number }>();
  return {
    isLimited(ip: string): boolean {
      const day = new Date().toISOString().slice(0, 10);
      const entry = hits.get(ip);
      if (!entry || entry.day !== day) return false;
      return entry.count >= maxPerDay;
    },
    registerHit(ip: string): void {
      const day = new Date().toISOString().slice(0, 10);
      const entry = hits.get(ip);
      if (!entry || entry.day !== day) {
        hits.set(ip, { day, count: 1 });
        return;
      }
      entry.count += 1;
    },
  };
}
