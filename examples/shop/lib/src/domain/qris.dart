/// QRIS, Indonesia's one QR code that any bank or e-wallet app pays: the code the shop shows for
/// one order, laid out as QRIS lays it out (EMV's merchant-presented mode).
///
/// The shop is made up, and so is its merchant ID: an app that scans the code finds no such shop,
/// and no money moves.
library;

/// The made-up shop's name, city and merchant ID (its NMID) on its codes.
const qrisMerchant = 'TOY BOX';
const qrisCity = 'JAKARTA';
const qrisMerchantId = 'ID1024121700001';

/// How long a code may be paid in, in seconds.
const qrisValidSeconds = 15 * 60;

/// How long the pretend bank takes to see a code paid, in ms. There is no bank behind it: it only
/// waits.
const qrisPaidMs = 3500;

/// How long "Paid" shows before the order goes through, in ms.
const qrisPaidShowMs = 1100;

/// Toy shops' merchant category code.
const _toyShops = '5945';

/// The code's text for an order of [total] rupiah with the bill number [bill]: each field its ID,
/// its length in two digits and its value, and a checksum of all before it at the end.
String qrisPayload({required int total, required String bill}) {
  String field(String id, String value) =>
      '$id${value.length.toString().padLeft(2, '0')}$value';
  final text = [
    // The layout's version, and a code for one payment only.
    field('00', '01'),
    field('01', '12'),
    // The shop, as QRIS knows it: its merchant ID, and a small business.
    field(
      '51',
      field('00', 'ID.CO.QRIS.WWW') +
          field('02', qrisMerchantId) +
          field('03', 'UMI'),
    ),
    field('52', _toyShops),
    // Rupiah, by its ISO 4217 number, and how many.
    field('53', '360'),
    field('54', '$total'),
    field('58', 'ID'),
    field('59', qrisMerchant),
    field('60', qrisCity),
    field('62', field('01', bill)),
    // The checksum's own ID and length are part of what it sums.
    '6304',
  ].join();
  return '$text${crc16(text).toRadixString(16).toUpperCase().padLeft(4, '0')}';
}

/// The CRC-16/CCITT-FALSE checksum of [text], which is ASCII: polynomial 0x1021, starting from
/// 0xFFFF. "123456789" sums to 0x29B1.
int crc16(String text) {
  var crc = 0xFFFF;
  for (final unit in text.codeUnits) {
    crc ^= unit << 8;
    for (var bit = 0; bit < 8; bit++) {
      crc = (crc & 0x8000) != 0
          ? ((crc << 1) ^ 0x1021) & 0xFFFF
          : (crc << 1) & 0xFFFF;
    }
  }
  return crc;
}
