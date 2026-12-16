// Editable columns of the athlete record (athletes + athlete_private), with their pt-PT labels.
// The same list drives the edit form, the server-side whitelist in saveAthlete and the history descriptions.

export type FieldType = 'text' | 'date' | 'bool' | 'optbool' | 'select' | 'textarea';
export type FieldTable = 'athletes' | 'private';
export type Field = {
  key: string;
  label: string;
  type: FieldType;
  table: FieldTable;
  options?: { value: string; label: string }[];
  required?: boolean;
};

export const STATUS_OPTIONS = [
  { value: 'active', label: 'Ativo' },
  { value: 'injured', label: 'Lesionado' },
  { value: 'inactive', label: 'Inativo' },
];
export const SEX_OPTIONS = [
  { value: 'M', label: 'M' },
  { value: 'F', label: 'F' },
  { value: 'O', label: 'Outro' },
];
export const CONSENT_BY_OPTIONS = [
  { value: 'self', label: 'O próprio' },
  { value: 'guardian', label: 'Encarregado' },
];

const A = (key: string, label: string, type: FieldType = 'text', extra: Partial<Field> = {}): Field =>
  ({ key, label, type, table: 'athletes', ...extra });
const P = (key: string, label: string): Field => ({ key, label, type: 'text', table: 'private' });

export const FIELDS: Field[] = [
  A('first_name', 'Nome', 'text', { required: true }),
  A('last_name', 'Apelido', 'text', { required: true }),
  A('date_of_birth', 'Data de nascimento', 'date'),
  A('sex', 'Sexo', 'select', { options: SEX_OPTIONS }),
  A('status', 'Estado', 'select', { options: STATUS_OPTIONS, required: true }),
  A('membership_number', 'N.º de sócio'),
  A('join_date', 'Data de entrada', 'date'),
  A('is_member', 'Sócio', 'bool'),
  A('in_school', 'Escola', 'bool'),
  A('ftp_licence', 'Licença FTP'),
  A('licence_expiry', 'Validade da licença', 'date'),
  A('medical_exam_expiry', 'Exame médico', 'date'),
  A('phone', 'Contacto principal'),
  A('guardian_name', 'Encarregado de educação'),
  A('guardian_phone', 'Telefone do encarregado'),
  A('guardian_relationship', 'Parentesco'),
  A('emergency_name', 'Contacto de emergência'),
  A('emergency_phone', 'Telefone de emergência'),
  P('nif', 'NIF'),
  P('address', 'Morada'),
  P('postal_code', 'Código postal'),
  P('locality', 'Localidade'),
  P('parish', 'Freguesia'),
  P('municipality', 'Concelho'),
  P('district', 'Distrito'),
  P('email', 'Email'),
  P('guardian_email', 'Email do encarregado'),
  A('consent_date', 'Data do consentimento', 'date'),
  A('image_consent', 'Consentimento de imagem', 'optbool'),
  A('consent_by', 'Consentimento dado por', 'select', { options: CONSENT_BY_OPTIONS }),
  A('level_swim', 'Nível natação'),
  A('level_bike', 'Nível ciclismo'),
  A('level_run', 'Nível corrida'),
  A('equipment_notes', 'Equipamento', 'textarea'),
  A('notes', 'Notas', 'textarea'),
];

export const FIELD_BY_KEY = new Map(FIELDS.map((f) => [f.key, f]));

/** Labels for columns that appear in the change log but are not edited on the form. */
export const EXTRA_LABELS: Record<string, string> = {
  group_id: 'Grupo',
  photo_path: 'Fotografia',
};

export function fieldLabel(key: string): string {
  return FIELD_BY_KEY.get(key)?.label ?? EXTRA_LABELS[key] ?? key;
}
