'use client';

/** Opens the browser's print dialog, whose "Guardar como PDF" saves the report. */
export function PrintButton() {
  return <button type="button" className="btn primary" onClick={() => window.print()}>Guardar PDF / Imprimir</button>;
}
