// Excel export in the browser. The panel's own route (/exportar/ficheiro) forwards the request to the
// `export-xlsx` Edge Function with the admin's session, so the browser stays same-origin (no CORS) and
// the file name comes from the function's content-disposition.

export type ExportScope = 'all' | 'template';

/** `attachment; filename="x.xlsx"` (or RFC 5987 `filename*=UTF-8''x.xlsx`) → `x.xlsx`. */
export function filenameFromDisposition(header: string | null, fallback: string): string {
  if (!header) return fallback;
  const star = /filename\*\s*=\s*UTF-8''([^;]+)/i.exec(header);
  if (star) return decodeURIComponent(star[1].trim());
  const plain = /filename\s*=\s*"?([^";]+)"?/i.exec(header);
  return plain ? plain[1].trim() : fallback;
}

export class ExportError extends Error {}

export async function downloadExport(scope: ExportScope): Promise<void> {
  const res = await fetch('/exportar/ficheiro', {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({ scope }),
  });
  if (res.status === 401) {
    window.location.assign(`/entrar?voltar=${encodeURIComponent(window.location.pathname)}`);
    return;
  }
  if (!res.ok) {
    const body = await res.json().catch(() => ({} as { error?: string }));
    throw new ExportError(body.error ?? 'Não foi possível gerar o ficheiro. Tente novamente.');
  }
  const blob = await res.blob();
  const name = filenameFromDisposition(res.headers.get('content-disposition'), scope === 'template' ? 'modelo.xlsx' : 'exportacao.xlsx');
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = name;
  document.body.appendChild(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 10_000);
}
