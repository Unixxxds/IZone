import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_application_1/services/torrent_parser.dart';

Uint8List _bencode(String s) => Uint8List.fromList(utf8.encode(s));

void main() {
  group('TorrentParser', () {
    test('parses single-file torrent and computes exact info_hash', () {
      const infoDict = 'd6:lengthi1234567e4:name9:movie.mp412:piece lengthi16384e6:pieces20:01234567890123456789e';
      final bytes = _bencode('d8:announce20:http://tracker/annou4:info${infoDict}e');

      final info = TorrentParser.parse(bytes);

      expect(info.name, 'movie.mp4');
      expect(info.totalBytes, 1234567);
      expect(info.pieceLength, 16384);
      expect(info.pieceHashes, hasLength(1));
      expect(info.trackers, contains('http://tracker/annou'));
      expect(info.files, hasLength(1));
      expect(info.files.first.index, 1);
      expect(info.files.first.offset, 0);
      expect(info.files.first.fileName, 'movie.mp4');
      expect(info.files.first.isVideo, isTrue);
      expect(
        info.infoHash,
        sha1.convert(utf8.encode(infoDict)).toString().toLowerCase(),
      );
    });

    test('parses multi-file torrent and filters video entries', () {
      const file1 = 'd6:lengthi1048576e4:pathl8:Season 18:ep01.mkvee';
      const file2 = 'd6:lengthi512e4:pathl10:README.txtee';
      const file3 = 'd6:lengthi2097152e4:pathl8:Season 18:ep02.mp4ee';
      const infoDict =
          'd5:filesl$file1$file2${file3}e4:name11:My Show Pack12:piece lengthi16384e6:pieces20:01234567890123456789e';
      // Fix byte length of "My Show Pack" (12 chars)
      final fixedInfoDict = infoDict.replaceFirst('11:My Show Pack', '12:My Show Pack');
      final bytes = _bencode('d4:info${fixedInfoDict}e');

      final info = TorrentParser.parse(bytes);

      expect(info.name, 'My Show Pack');
      expect(info.files, hasLength(3));
      expect(info.files[0].offset, 0);
      expect(info.files[1].offset, 1048576);
      expect(info.files[2].offset, 1048576 + 512);
      expect(info.videoFiles, hasLength(2));
      expect(info.videoFiles[0].index, 1);
      expect(info.videoFiles[0].fileName, 'ep01.mkv');
      expect(info.videoFiles[1].index, 3);
      expect(info.videoFiles[1].fileName, 'ep02.mp4');
      expect(info.totalBytes, 1048576 + 512 + 2097152);
    });

    test('throws FormatException on invalid data', () {
      expect(
        () => TorrentParser.parse(Uint8List(0)),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => TorrentParser.parse(_bencode('not-bencode')),
        throwsA(isA<FormatException>()),
      );
      expect(
        () => TorrentParser.parse(_bencode('d4:test3:abce')),
        throwsA(isA<FormatException>()),
      );
    });
  });
}

