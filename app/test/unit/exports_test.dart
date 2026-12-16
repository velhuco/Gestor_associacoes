import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:gestor_atletas/data/exports_repository.dart';

import '../fakes/fake_exports_source.dart';

void main() {
  test('scopes: coach in by_group only own; open mode or admin also all', () async {
    expect(await ExportsRepository(FakeExportsSource()).scopes(), [ExportScope.own]);
    expect(await ExportsRepository(FakeExportsSource(mode: 'open')).scopes(), [ExportScope.own, ExportScope.all]);
    expect(await ExportsRepository(FakeExportsSource(admin: true)).scopes(), [ExportScope.own, ExportScope.all]);
  });

  test('an admin with no groups gets only all', () async {
    expect(await ExportsRepository(FakeExportsSource(admin: true, mine: {})).scopes(), [ExportScope.all]);
  });

  test('filename from content-disposition, made safe, with a fallback', () {
    expect(exportFileName('attachment; filename="triatlo-viseu-own-2026-12-11.xlsx"', ExportScope.own), 'triatlo-viseu-own-2026-12-11.xlsx');
    expect(exportFileName('attachment; filename=clube-all-2026-12-11.xlsx', ExportScope.all), 'clube-all-2026-12-11.xlsx');
    expect(exportFileName('attachment; filename="../../etc/passwd"', ExportScope.own), 'passwd.xlsx');
    expect(exportFileName(null, ExportScope.all), 'exportacao-all.xlsx');
    expect(exportFileName('attachment', ExportScope.own), 'exportacao-own.xlsx');
  });

  test('download writes the bytes to the temp folder under the server name', () async {
    final dir = await Directory.systemTemp.createTemp('exp');
    addTearDown(() => dir.delete(recursive: true));
    final src = FakeExportsSource();
    final f = await ExportsRepository(src, tempDir: () async => dir).download(ExportScope.own);
    expect(src.requested, ['own']);
    expect(f.path, '${dir.path}/triatlo-viseu-own-2026-12-11.xlsx');
    expect(await f.readAsBytes(), [0x50, 0x4b, 0x03, 0x04]);
  });

  test('server and network failures become pt-PT messages', () {
    expect(exportErrorFor(403, '{"error":"Só pode exportar os seus grupos"}').message, 'Só pode exportar os seus grupos');
    expect(exportErrorFor(403, 'nope').message, 'Sem permissão para esta exportação.');
    expect(exportErrorFor(401, '{"error":"Sessão inválida"}').message, 'A sua sessão terminou. Entre de novo.');
    expect(exportErrorFor(500, '').message, 'Não foi possível gerar o ficheiro (erro 500). Tente de novo.');
    expect(const ExportError.offline().message, 'Sem rede. Tente de novo quando tiver ligação.');
  });
}
