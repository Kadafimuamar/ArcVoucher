# Arb Scan — Flare (chain 14), 2026-12-15

Read-only. RPC resmi `https://flare-api.flare.network/ext/C/rpc`, chain-id 14 terverifikasi live,
blok scan utama 76.891.574, gasPrice 500.000.000.150 wei, gas 250k ≈ $0,00049 (FLR $0,00395).
RPC ter-pace single-stream 0,35 dtk; 429/403: 0×. Metode: `arb-method/METHOD.md`
(gap → kedalaman → ukuran optimal numerik → bersih sesudah price impact + fee + gas).
Evidence: `evidence/scan3.py|log|json` (enumerasi+model), `scan4*.log` + `scan5.log` (validasi quoter),
`gt1-4.json` (GeckoTerminal, klaim enumerasi), `llama-yields.json` (DefiLlama yields, klaim APY).

## 1. DEX ber-isi (TVL terukur live dari saldo pool, 14 token utama, 261 pool)

| DEX | pool | TVL terukur |
|---|---:|---:|
| SparkDEX V4 (Algebra Integral, fee dinamis) | 32 | $7.518.027 |
| Enosys V3 | 66 | $3.084.294 |
| SparkDEX V3.1 | 123 | $2.971.548 |
| BlazeSwap (V2) | 30 | $442.807 |
| Enosys V2 | 10 | $43.815 |

Total terukur ≈ $14,06 jt (hanya pasangan dari 14 token; klaim DefiLlama SparkDEX ~$14,75 jt
konsisten arah). Factory/router/quoter kelimanya hidup (codesize 2.227–24.576).
Pool teratas: stXRP/FXRP SparkV4 $2.844.042; USDT0/USDC.e SparkV3.1 fee100 $2.001.051;
FXRP/USDT0 SparkV4 $1.086.152; stXRP/FXRP EnosysV3 $951.081; WFLR/USDT0 SparkV4 $914.490;
stFLR/WFLR SparkV4 $840.357; WFLR/FXRP SparkV4 $656.855; sFLR/WFLR SparkV4 $590.231.
Catatan: pool WETH/FXRP SparkV3.1 saldo WETH ≈ 0 (TVL semu satu sisi) — dikeluarkan dari kandidat.

## 2. Gap + ukuran optimal + bersih

Model single-range (virtual reserves dari L, cap saldo riil) atas semua rute pasangan-sama
antar-DEX (TVL ≥ $100, dua arah) + segitiga pool likuid teratas, ukuran optimal golden-section:

- Terbaik model: FXRP→USDT0 @SparkV3.1 fee500 (spot 0,73700) → USDT0→FXRP @SparkV4
  (spot 0,73348), ukuran $852,49, gross model +$1,616, net +$1,616.
- Segitiga terbaik model: FXRP→WFLR→USDT0→FXRP semua SparkV4, ukuran $131,47, net +$0,033.
- Sisanya ≤ +$0,0002 net (debu di bawah gas praktis).

**Validasi quoter membunuh keduanya (quoter = ground truth eksekusi):**

- Rute FXRP/USDT0, quoter SparkV3.1 + Algebra (deployer=0 = default; deployer eksplisit revert):
  100 FXRP → 73,629 USDT0 → 99,748 FXRP = **−0,252 FXRP (−0,25%)**; 1.160 FXRP → −3,326 FXRP;
  optimal quoter di batas bawah ukuran, tetap negatif. Penyebab: sisi beli Algebra efektif
  0,73837 USDT0/FXRP (+0,67% di atas spot 0,73348) walau fee nominal 500 ppm — fee dinamis
  Algebra Integral tidak tertangkap model fee-tetap; sisi jual efektif 0,73321 (−0,04%).
- Segitiga SparkV4 quoter: 178 FXRP → 176,314 FXRP = **−1,686 FXRP (−0,95%)**.

Keputusan arb: **Flare kosong untuk arb ekonomis** pada snapshot ini — pool ber-isi rapat
(gap spot pasangan likuid < fee gabungan), kandidat model satu-satunya mati di quoter.
Executor tidak diuji (tidak ada pemicu peluang bersih). Tidak ada monitor terpasang.

## 3. Oracle FTSO (bawaan chain, segar)

FtsoV2 dari FlareContractRegistry: `0x7bde3df0624114edb3a67dfe6753e62f4e7c1d20`.
Feed umur 0–1 dtk saat dibaca: FLR/USD 0,00395088; XRP/USD 0,738215; ETH/USD 1.371,512;
BTC/USD 44.597,21. Deviasi pool likuid vs oracle: FXRP/USDT0 SparkV4 −0,64% (TVL $1,09 jt),
EnosysV3 −0,40% ($481 rb), SparkV3.1 −0,16% ($369 rb); WFLR pool likuid dalam ±0,27%.
Deviasi FXRP −0,64% adalah konvergensi-oracle, bukan round-trip terkunci, dan sisi beli
Algebra efektif justru di atas oracle (0,73837 vs 0,738215) — tidak ada eksekusi bersih.
Deviasi besar hanya di pool debu (FXRP fee100 +82% TVL $329; USDT/FXRP −31% TVL $387) —
plafon eksekusi ≈ $0. Feed tidak basi; tidak ada konsumen stale yang perlu dicek.
eUSDT diperdagangkan ~$0,9497 (diskon ~5% persisten, suplai 42.227) — token jembatan lama
