import 'dart:io';

import 'package:maison_agent/files.dart';
import 'package:test/test.dart';

void main() {
  test('nom de fichier sans chemin ni caractère interdit', () {
    expect(safeName('photo.jpg'), 'photo.jpg');
    expect(safeName(r'..\..\Windows\evil.exe'), 'evil.exe');
    expect(safeName('../../etc/passwd'), 'passwd');
    expect(safeName('a:b*c?.txt'), 'a_b_c_.txt');
    expect(safeName('...'), 'fichier');
    expect(safeName(''), 'fichier');
    expect(safeName('${'x' * 300}.pdf').length, 180);
    expect(safeName('${'x' * 300}.pdf'), endsWith('.pdf'));
  });

  test('un fichier existant n\'est jamais écrasé', () {
    final dir = Directory.systemTemp.createTempSync('lh');
    addTearDown(() => dir.deleteSync(recursive: true));
    expect(uniqueFile(dir.path, 'a.txt').path, endsWith('a.txt'));
    File('${dir.path}${Platform.pathSeparator}a.txt').writeAsStringSync('1');
    expect(uniqueFile(dir.path, 'a.txt').path, endsWith('a (1).txt'));
  });
}
