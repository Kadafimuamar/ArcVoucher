# X Layer — Enumerasi DEX, Arb Ukuran Optimal, Oracle, Flash Loan, Yield

Tanggal: 2026-12-15. Read-only. Satu chain: X Layer.
RPC resmi docs OKX: `https://rpc.xlayer.tech` — `eth_chainId` = `0xc4` = **196** terverifikasi live.
Blok terukur: 78.553.445 (awal) s.d. 78.554.171 (akhir), ~08:14–08:27 UTC.
Gas live: `eth_gasPrice` 20.000.001 wei (0,02 gwei), baseFee 20.000.000 wei.
OKB oracle Aave: $79,304783. Gas rute 300k ≈ $0,00048 — gas bukan penghalang.
429/403: **0×** di semua stage. Tidak ada transaksi/deploy/modal.

Metode: `~/workspace/bug-bounty/arb-method/METHOD.md` — gap → kedalaman →
ukuran optimal (pencarian numerik log-grid + refinement atas quoter/model,
bukan sampel tetap) → accounting bersih (gap − price impact − fee − gas) →
keputusan. Pinjaman = ukuran optimal rute, bukan kapasitas.

## 1. DEX ber-isi vs debu

Sumber enumerasi: GeckoTerminal API (26 DEX terindeks di x-layer, dibaca
2026-12-15 08:16 UTC) + DefiLlama (klaim, tidak dipakai sebagai bukti) —
semua angka TVL di bawah **terukur live** dari saldo pool × harga oracle Aave,
census pasangan token mayor (USDT0/USD₮0, USDG, USDC, USDC lama, USDT bridged,
WOKB, xBTC, xETH, xSOL, GHO, USDe, xBETH, xOKSOL) di factory Uniswap V3/V2
dan PotatoSwap V3/V2, plus pool Curve/Okie/DYOR dari GeckoTerminal.

Factory/router terverifikasi live (codesize): Uniswap V3 factory
`0x4B2ab38DBF28D31D467aA8993f6c2585981D6804` 24.535 B; SwapRouter02 24.497 B;
Universal Router `0xDa00aE15d3A71466517129255255db7c0c0956d3` 21.738 B;
QuoterV2 8.273 B; Permit2 kanonis 9.152 B; Uniswap V2 factory
`0xDf38F24fE153761634Be942F9d859f3DBA857E95` 13.859 B (allPairsLength 14.215);
V4 PoolManager `0x360E68faCcca8cA495c1B759Fd9EEe466db9FB32` 24.009 B;
PotatoSwap V3 factory `0xa1415fAe79c4B196d087F02b8aD5a622B8A827E5` 23.759 B;
PotatoSwap V2 router 18.377 B (factory terbaca live
`0x630db8e822805c82ca40a54dae02dd5ac31f7fcf`); Curve AddressProvider
`0x5ffe7FB82894076ECB99A30D6A32e969e6e35E98` 2.816 B; Multicall3 hidup.

| DEX | TVL mayor terukur live | Catatan |
|---|---:|---|
| Uniswap V3 | **$16.922.252** (17 pool >$1k) | pool teratas di bawah |
| Uniswap V4 | kustodi mayor PoolManager **≈$4.284.000** | USDT0 1.950.568 + USDG 466.082 + USDC 1.861.920 + WOKB 73,909 |
| Curve | **$600.772** (2 pool) | USDC/USD₮0 $300.493; USDG/USD₮0 $300.279 |
| PotatoSwap V2 | **$571.038** (2 pool mayor) | USDT/WOKB $381.183; USD₮0/WOKB $189.855 |
| PotatoSwap V3 | **$106.949** (3 pool) | USD₮0/WOKB $53.896; USDT/USD₮0 $40.988; USDG/USD₮0 $12.065 |
| OkieSwap V3 | $6.329 | USDT/USD₮0, spot live 1,00018 (klaim GT 0,5917 basi/salah) |
| DYORSwap | $451 mayor | pool meme teratas klaim GT $154.179, tidak diverifikasi |
| QuickSwap V3 | debu | pool teratas klaim GT $9.804, volume $44/24j |
| 18 DEX GT lain | debu/tidak terverifikasi | AbstraDEX, iZiSwap, DackieSwap, Revoswap, Satori, TitanDEX, StationDEX, JaceSwap, PassDEX, LFGSwap, OkoSwap, GammaSwap, dll. — tidak ada pool mayor ber-isi di census factory; klaim DefiLlama untuk semuanya ≤~$16k kecuali yang sudah terukur di atas |

Pool teratas Uniswap V3 (saldo live, blok 78.553.615):
USDG/USD₮0 0,01% $3.113.366; USDG/USDC 0,01% $3.008.560;
USDG/xETH 0,05% $1.931.340; USDG/xSOL 0,05% $1.721.299;
USDG/xBTC 0,05% $1.616.946; USD₮0/USDC 0,01% $1.435.182;
USDC/WOKB 0,05% $1.055.114; USDG/WOKB 0,05% $1.022.664;
xBETH/xETH 0,01% $592.607; xOKSOL/xSOL 0,01% $585.359
(saldo xOKSOL hanya 0,0737 — harga di tepi range).
Di luar census mayor, pool xStock Uniswap V3 besar (klaim GT: wQQQx/USDC
reserve $2,82jt, wTSLAx/USDC $1,38jt) — tidak masuk rute karena tidak ada
venue kedua untuk token yang sama dan tidak ada flash loan tokennya.

V4 pool stable terukur via `extsload` PoolManager: USDG/USD₮0 lpFee 9 ppm,
tick 8, liquidity 5,03e14; USDC/USD₮0 lpFee 48 ppm, tick −8, L 3,81e15;
USDC/USDG lpFee 70 ppm, tick 1, L 6,31e14. Spot V4 = spot V3 (tick sama).
