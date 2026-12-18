/// Golden fingerprints of Levels 1–100 for the current `generatorVersion`,
/// of Hidden Layer positions for Levels 100–200 for the current
/// `hiddenLayerVersion`, and of Obstacle schedules for Levels 250–350 for
/// the current `obstacleVersion` (ADR 0002). Shared by `golden_test.dart` (VM,
/// dart2js, dart2wasm) and `tool/golden.dart` (AOT; `--print` regenerates
/// all tables).
library;

import 'package:flaszki_logic/flaszki_logic.dart';
// ignore: implementation_imports
import 'package:flaszki_logic/src/prng.dart' show mul32;

/// FNV-1a-style 32-bit fingerprint of a Level's Flasks and Goal Queue,
/// platform-stable (uint32 ops via [mul32] only).
int levelHash(Level level) {
  var h = 0x811c9dc5;
  void add(int x) => h = mul32(h ^ x, 0x01000193);
  add(level.flasks.length);
  for (final f in level.flasks) {
    add(0x100 + f.layers.length);
    f.layers.forEach(add);
  }
  add(0x200 + level.goalQueue.length);
  level.goalQueue.forEach(add);
  return h;
}

/// FNV-1a-style 32-bit fingerprint of a Level's Hidden Layer positions,
/// platform-stable (uint32 ops via [mul32] only).
int hiddenHash(Level level) {
  var h = 0x811c9dc5;
  void add(int x) => h = mul32(h ^ x, 0x01000193);
  add(0x300 + level.hidden.length);
  for (final (f, l) in level.hidden) {
    add(f);
    add(l);
  }
  return h;
}

/// FNV-1a-style 32-bit fingerprint of a Level's Obstacle schedule,
/// platform-stable (uint32 ops via [mul32] only).
int obstacleHash(Level level) {
  var h = 0x811c9dc5;
  void add(int x) => h = mul32(h ^ x, 0x01000193);
  add(0x400 + level.obstacles.length);
  for (final o in level.obstacles) {
    switch (o) {
      case FrozenFlask(:final k, :final d, :final flask):
        add(1);
        add(k);
        add(d);
        add(flask);
      case FrozenColor(:final k, :final d, :final color):
        add(2);
        add(k);
        add(d);
        add(color);
      case Shuffle(:final k, :final cycle):
        add(3);
        add(k);
        add(0x500 + cycle.length);
        cycle.forEach(add);
    }
  }
  return h;
}

const int goldenGeneratorVersion = 1;

/// `goldenHashes[n - 1]` = `levelHash(generate(n).level)`.
const List<int> goldenHashes = [
  0x0f3d9370,
  0xfeeb216e,
  0xd163692a,
  0xba12d0c5,
  0x32f260e0,
  0xb870de3d,
  0xa5388b13,
  0xc8ee0ef7,
  0x2307956d,
  0x1a506a3c,
  0x11d1dbc1,
  0xdbc83330,
  0x29df53de,
  0x5355d182,
  0x2c9addbb,
  0xf6c310fc,
  0x7d898b90,
  0xffef486c,
  0x628c8d50,
  0x8e37e77e,
  0x21ba4d8f,
  0x1da4d6ad,
  0x40871f6f,
  0x58bc3ae5,
  0x142c7af4,
  0x90b647f9,
  0x8a819afb,
  0x6f120144,
  0x5965f67c,
  0xd2721ae3,
  0x9f817fc4,
  0x21012294,
  0x02ab2f00,
  0xfdaebef4,
  0xf2dea231,
  0x4dbd2827,
  0x008baa19,
  0xc7cfbc1b,
  0x8c1dc2bb,
  0x194be160,
  0xd3f5fbb7,
  0x0c48ae62,
  0xb768931b,
  0xda2ce844,
  0x3a648ed1,
  0x614f5e0f,
  0x08a472a1,
  0x8c63c6fc,
  0xc138d6a7,
  0x59be6499,
  0xb9b4ed8d,
  0x2168ede3,
  0xf0c554db,
  0x7b41b8f2,
  0x1472f1a1,
  0x302e7a84,
  0x929ac3db,
  0x5341f575,
  0x315bfea9,
  0xc74cb613,
  0x88aa6147,
  0xc2eae18c,
  0xb410da9b,
  0x03746f07,
  0x93037855,
  0x25005e48,
  0x67d64709,
  0xd73e17c8,
  0x33cd5871,
  0xece74381,
  0x6e6b2be5,
  0x8a50614c,
  0xd02eb567,
  0x5783b6f2,
  0x85a7b4d9,
  0xedf13945,
  0x9e02ae35,
  0x5ae975c0,
  0x35aff48f,
  0x51244ba3,
  0x8aa933d7,
  0xabfe3755,
  0xa360c775,
  0x6a839d42,
  0x87101433,
  0xf15be78c,
  0x0ac3a465,
  0xff308239,
  0x400a0b85,
  0x243ffde5,
  0x7fe239bd,
  0x35d4a478,
  0x97159d9b,
  0xa74572af,
  0x028f8cb3,
  0x48a0f8fe,
  0x57bc4cf3,
  0x25678b4a,
  0xeecf65d9,
  0x0105943f,
];

const int goldenHiddenLayerVersion = 1;

/// `goldenHiddenHashes[n - 100]` = `hiddenHash(generate(n).level)`.
const List<int> goldenHiddenHashes = [
  0xa7789c2d, // 100
  0x6484fea7, // 101
  0x668501cd, // 102
  0x0c6eadd0, // 103
  0x5a73a5c8, // 104
  0x7e761d0b, // 105
  0xf37d90ff, // 106
  0x168006af, // 107
  0xc269bc24, // 108
  0x668501cd, // 109
  0xcb7b1370, // 110
  0xa7c0a4d3, // 111
  0xa0ca5a81, // 112
  0x3154ac94, // 113
  0xfd14d986, // 114
  0x188009d5, // 115
  0xf5256869, // 116
  0x1948992c, // 117
  0xd21a73fc, // 118
  0xc35a2794, // 119
  0x92ac1767, // 120
  0x4236fa46, // 121
  0x92456042, // 122
  0x70dad294, // 123
  0xfc0120dc, // 124
  0x3eb58c37, // 125
  0x9ca0de95, // 126
  0xd8d6ab24, // 127
  0xb2a6306f, // 128
  0x1be465ac, // 129
  0x51887286, // 130
  0x5e86844b, // 131
  0x8d7b52eb, // 132
  0x3c3abb8d, // 133
  0x36ed63a2, // 134
  0xbedb3e8c, // 135
  0xf63e3db6, // 136
  0x88fdc35c, // 137
  0xe81690bc, // 138
  0x50c5231d, // 139
  0xe0bf7ba5, // 140
  0x840dec7f, // 141
  0xfeb20cc4, // 142
  0x292b91dd, // 143
  0x47a31a38, // 144
  0x7b52e995, // 145
  0x8aecbf95, // 146
  0x7c1dda87, // 147
  0x634ff2ab, // 148
  0x1dbbdf4d, // 149
  0x0b50007e, // 150
  0x40f99a79, // 151
  0xa5857e59, // 152
  0xf3a1ca6e, // 153
  0x0cc8da6c, // 154
  0xd3ce6434, // 155
  0x85b08269, // 156
  0x7546dfa6, // 157
  0x42613fff, // 158
  0x0b156dbe, // 159
  0x4dc8d40c, // 160
  0x5f7d0656, // 161
  0xb4ef8a96, // 162
  0xecff6fe4, // 163
  0xb02fc98d, // 164
  0xb910372e, // 165
  0xc6edcb5a, // 166
  0x3cbcba7d, // 167
  0xc96dc160, // 168
  0x38e0d869, // 169
  0xbd431f78, // 170
  0x30e669ea, // 171
  0xec4e5812, // 172
  0xe89d45b1, // 173
  0xa82aa139, // 174
  0x712527d1, // 175
  0x5dd73950, // 176
  0x47ac9cba, // 177
  0x5d294d0d, // 178
  0x3c386f37, // 179
  0x7eda6d3a, // 180
  0xf811a1b2, // 181
  0xbeb4e421, // 182
  0x4e229f79, // 183
  0x3607672b, // 184
  0xebc30240, // 185
  0x666aa73c, // 186
  0xfcad17fc, // 187
  0xdafcc0e6, // 188
  0x42887aa0, // 189
  0x7734eb90, // 190
  0x7a95b750, // 191
  0xa8ed3455, // 192
  0xa5ce471e, // 193
  0xaf01eda8, // 194
  0xbfa2475e, // 195
  0xb2ee08bd, // 196
  0xf6c46226, // 197
  0xa000e17e, // 198
  0x6fe30265, // 199
  0x6b25107d, // 200
];

/// `goldenObstacleHashes[n - 250]` = `obstacleHash(generate(n).level)`.
const int goldenObstacleVersion = 1;
const List<int> goldenObstacleHashes = [
  0x0506111f, // 250
  0xa53f1bd0, // 251
  0x03625a08, // 252
  0x091fe4dc, // 253
  0xb23f3047, // 254
  0x0506111f, // 255
  0x0e1fecbb, // 256
  0x091fe4dc, // 257
  0x04fd30a6, // 258
  0xae3f29fb, // 259
  0x0506111f, // 260
  0x8a033d29, // 261
  0xa4a4ecbf, // 262
  0x4cf9df1a, // 263
  0x375212e5, // 264
  0x0506111f, // 265
  0x58f3cd80, // 266
  0x8a45bbc7, // 267
  0x3d521c57, // 268
  0x41f9cdc9, // 269
  0x0506111f, // 270
  0x4e53652a, // 271
  0x6e173aa2, // 272
  0xa4fdfc19, // 273
  0x0802c180, // 274
  0x0506111f, // 275
  0x1cc69238, // 276
  0x67446737, // 277
  0x199d8470, // 278
  0x98ca77e1, // 279
  0x0506111f, // 280
  0x37226bdd, // 281
  0x26ffa4c3, // 282
  0xa736bbe1, // 283
  0x9a072365, // 284
  0x0506111f, // 285
  0x29ffa97c, // 286
  0xa936bf07, // 287
  0x9caed1b1, // 288
  0x22877756, // 289
  0x0506111f, // 290
  0x29f7696a, // 291
  0xcaa76728, // 292
  0xb2483956, // 293
  0xaf6ae287, // 294
  0x0506111f, // 295
  0x355682c5, // 296
  0xaf6ae287, // 297
  0x960bb322, // 298
  0x3d568f5d, // 299
  0x0506111f, // 300
  0xe6ddd3f7, // 301
  0x916627a1, // 302
  0x29632b52, // 303
  0xb6d8946d, // 304
  0x0506111f, // 305
  0x03a2babc, // 306
  0x1115bb21, // 307
  0xff717ac6, // 308
  0x225a4f6d, // 309
  0x0506111f, // 310
  0xa4187c44, // 311
  0xc6cf7f76, // 312
  0x5e676677, // 313
  0xd3cf93ed, // 314
  0x0506111f, // 315
  0xcdc7f9bd, // 316
  0x1fd354d4, // 317
  0x3b7f9ae3, // 318
  0xfc7d30fa, // 319
  0x0506111f, // 320
  0xf0a9e191, // 321
  0xad5dfb72, // 322
  0x1c04374f, // 323
  0xb4667760, // 324
  0x0506111f, // 325
  0x15fdcb2a, // 326
  0x79dc338e, // 327
  0xe6b636b1, // 328
  0x8505e156, // 329
  0x0506111f, // 330
  0xbe3cbdcc, // 331
  0x4dc2046d, // 332
  0x1522dfb7, // 333
  0x20a59e4d, // 334
  0x0506111f, // 335
  0xd3a159b9, // 336
  0x046fa52b, // 337
  0x0131644a, // 338
  0xfded2284, // 339
  0x0506111f, // 340
  0x8434385d, // 341
  0x7969cf8f, // 342
  0x1078387a, // 343
  0xe8d1f393, // 344
  0x0506111f, // 345
  0x0b07fb9d, // 346
  0x27cab340, // 347
  0xb9d481c4, // 348
  0x1fabb010, // 349
  0x0506111f, // 350
];
