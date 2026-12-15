# Metode Arbitrage DEX — Referensi Tertulis

Disusun 2026-12-15 atas koreksi user: hal dasar arb didapat dari referensi +
riset, bukan diajari user. Dokumen ini adalah metode yang WAJIB dipakai
sebelum pindai arb apa pun: gap antar pool dulu → kedalaman pool → ukuran
optimal → accounting bersih → keputusan. Executor terakhir.

Pemisahan bukti: **[R]** = terbukti/dikutip dari referensi di §8;
**[D]** = diturunkan sendiri dan diverifikasi numerik di dokumen ini;
**[A]** = asumsi yang belum terbukti, tidak boleh jadi dasar verdict.

---

## 1. Price impact & slippage

### 1.1 V2 constant product [R]

Pool reserves (x, y), invariant x·y = k, harga spot token0 dalam token1
P = y/x. Input Δx dengan fee f (γ = 1 − f diterapkan ke input):

    Δy = γ·Δx·y / (x + γ·Δx)

Harga eksekusi rata-rata = Δy/Δx = γ·P / (1 + γ·Δx/x). Jadi price impact
relatif terhadap spot ≈ Δx/x untuk ukuran kecil, dan harga spot akhir
bergerak ≈ (1 + Δx/x)² — dua kali gerakan harga rata-rata. Setiap unit
berikutnya dibayar lebih buruk dari unit sebelumnya; itulah price impact,
bukan fee dan bukan bug. [R1][R2][R3]

**Price impact ≠ slippage.** Price impact = gerakan harga yang disebabkan
trade sendiri, terhitung pasti dari state pool saat quote. Slippage =
selisih quote vs eksekusi karena transaksi lain mengubah pool di antaranya.
Slippage tolerance ditegakkan on-chain sebagai amountOutMin. [R3]

### 1.2 V3 concentrated liquidity [R]

Posisi LP di range [Pa, Pb] berperilaku seperti pool V2 dengan reserves
virtual (x_v = L/√P, y_v = L·√P, x_v·y_v = L²) di dalam range; reserves
riil lebih kecil, dan di luar range posisi inert (satu token saja).
Persamaan swap fundamental di dalam satu range tick (L konstan):

    Δy = L · Δ√P        Δx = L · Δ(1/√P)

Konsekuensi untuk arb: (a) kedalaman efektif di harga berjalan ditentukan
L aktif, bukan saldo token pool; (b) begitu swap menyeberangi tick, L
berubah (posisi masuk/keluar range) sehingga kurva piecewise — rumus
tertutup satu-range tidak lagi berlaku, ukuran optimal harus dipecahkan
numerik (simulasi quoter / optimasi konveks §5.2); (c) plafon output kaki
V3 adalah saldo riil token keluar di pool, bukan reserves virtual. [R4][R5]

## 2. Ukuran optimal arb

Prinsipnya satu: **berhenti di titik harga marginal sesudah fee sama dengan
harga lawan.** Beli lebih sedikit = profit tertinggal; beli lebih banyak =
unit terakhir dibeli lebih mahal dari harga jualnya. [R6]

### 2.1 Satu pool vs harga eksternal P* [R]

Pool (x, y), fee γ, harga eksternal P* (token1 per token0). Input optimal
token1 untuk membeli token0 yang dijual di harga P*:

    Δy* = ( √(γ·x·y·P*) − y ) / γ        (hanya bila positif)

Syarat positif = P* > P/γ: gap harus melewati fee dulu sebelum ada ukuran
positif apa pun. Bentuk setara untuk arah sebaliknya ada di literatur
sebagai "optimal corrective trade" beserta pita no-trade: trade korektif
hanya layak bila gap melewati fee + price impact + biaya eksekusi tetap.
[R6][R7]

### 2.2 Dua pool pasangan sama — bentuk tertutup [D, pendekatan R8]

Pool A reserves (a, b), pool B reserves (c, d), token0/token1 sama, faktor
fee γ di kedua kaki. Input x token0 ke A → y token1 → B → z token0:

    y = γ·x·b/(a + γ·x)        z = γ·y·c/(d + γ·y)
    profit(x) = z − x,  cekung (naik, puncak, turun, negatif)

Titik optimal dari dz/dx = 1:

    x* = ( γ·√(a·b·c·d) − d·a ) / ( γ·(d + γ·b) )

Syarat profit ada: x* > 0 ⟺ γ²·b·c > d·a ⟺ harga A (b/a) melebihi harga B
(d/c) dengan faktor > 1/γ² — gap spot harus melewati **dua** fee sebelum
ukuran positif ada. Fee berbeda per kaki (γ1, γ2): ganti γ² → γ1·γ2 dan
γ di penyebut mengikuti kaki masing-masing; penurunan sama. [D]

Verifikasi numerik penurunan ini (2026-12-15): contoh kerja literatur
(pool A 2.000 ETH/6.000.000 USDC harga 3.000; pool B 1.000/3.060.000 harga
3.060; fee 0,3% dua kaki; input USDC) → x* = 13.910,76 USDC, profit kotor
96,27 USDC — cocok contoh terbit "~14.000 masuk, ~$96 kotor; 30.000 masuk
berbalik rugi ~$31". Gap 2% hanya berlaku untuk dolar pertama; ~0,6%
volume habis jadi fee dua pool. [D][R9]

### 2.3 Peran gas & accounting bersih [R][D]

Gas adalah biaya tetap per transaksi, tidak tergantung ukuran (dalam
rentang wajar). Maka:

    bersih(x) = profit_kotor(x) − gas − tip/prioritas − fee_flashloan

Keputusan eksekusi: eksekusi hanya bila bersih(x*) > 0 dengan margin
keamanan. Gas tidak mengubah x* (turunannya nol), tapi menentukan apakah
peluang layak sama sekali — plafon profit kotor rute kecil sering di bawah
gas, dan itu membunuh peluang seberapa pun besar gap persentasenya. [R6][R7]

### 2.4 Rute campuran V2/V3/multi-kaki: numerik [R]

Tidak ada bentuk tertutup umum bila ada kaki V3 (L piecewise per tick) atau
>2 kaki. Metode sah: (a) simulasi quoter round-trip sebagai fungsi ukuran
lalu pencarian maksimum 1-D (ternary/golden-section atas log-ukuran,
batas atas plafon saldo pool) — profit cekung sehingga pencarian sah;
(b) formulasi optimasi konveks jaringan CFMM (Angeris–Chitra): routing
optimal tanpa biaya tetap adalah program konveks, deteksi arb adalah kasus
khususnya; dengan biaya tetap menjadi mixed-integer, diselesaikan heuristik
konveks. Ukuran sampel tetap ($1/$10k/$50k) BUKAN metode: ia menebak ukuran
dari luar, melewatkan optimum, dan verdict "kosong" darinya tidak sah. [R10][R11]

## 3. Eksekusi atomic flash-loan

Struktur baku searcher [R12][R13][R14]:

1. Kontrak executor memanggil flashLoan(token, assets, data) — Morpho Blue:
   fee 0, akses seluruh saldo token kontrak Morpho, callback
   onMorphoFlashLoan(assets, data), repayment ditarik via transferFrom
   sesudah callback; gagal bayar = seluruh transaksi revert. [R15][R16]
2. Di dalam callback: swap kaki 1, kaki 2 (, kaki 3), semua atomic.
3. **Ambang profit/revert di dalam kontrak:** require(hasil_akhir ≥
   pinjaman + fee_flash + ambang_minimum) sebelum approve repayment.
   Atomic menjaga urutan, bukan harga: gap semu menjadi revert bersih
   (hilang gas saja), tidak pernah jadi kerugian modal. [R12][R13]
4. **Sizing pinjaman = ukuran optimal x* rute itu** (§2), dibatasi plafon
   saldo pool kaki keluar dan kapasitas flash lender. Meminjam sebesar
   kapasitas lalu menukar semuanya ke pool tipis adalah kesalahan sizing:
   yang menggerakkan harga adalah ukuran swap, dan x* diturunkan dari
   kedalaman pool, bukan dari kapasitas pinjaman. Fee flash 0% tidak
   membenarkan ukuran berlebih. [D dari §2.2–2.3]
5. Accounting bersih dicatat per eksekusi: hasil akhir − pinjaman −
   fee_flash − gas − tip. Trigger owner-only; callback menolak
   msg.sender selain lender; residual executor sesudah eksekusi = 0. [R14][R15]

Kode open-source pola ini: flashbots/simple-arbitrage (BundleExecutor,
2-pool WETH), flashbots/simple-blind-arbitrage (BlindBackrun +
BlindBackrunFlashLoan via Aave, perhitungan optimal on-chain), Paradigm
Artemis (framework searcher). [R14][R17]

## 4. Slicing/TWAP vs atomic satu ukuran

- **Pool sama, transaksi sama:** memotong order jadi irisan-irisan tidak
  mengubah hasil — kurva AMM aditif, total output irisan = output ukuran
  total (fee per irisan malah bisa memperburuk). Disiplin potongan di sini
  diterjemahkan jadi disiplin ukuran total x*: ambil potongan demi
  potongan secara konseptual sampai potongan marginal tidak lagi profit;
  jumlahnya adalah x*. [D dari §1.1/§2.2]
- **Antar pool:** membagi beban menurut kedalaman tiap pool menaikkan total
  yang bisa diambil sebelum impact memakan gap — ini routing/split optimal
  §2.4/§5.2, bukan slicing waktu. [R10]
- **Antar waktu (TWAP):** model Almgren–Chriss (2001): eksekusi bertahap
  menukar temporary impact (turun bila lambat) melawan timing risk (harga
  drift selama menunggu). Relevan untuk likuidasi/akuisisi besar di pasar
  order-book; untuk arb atomic, menunggu antar irisan menghancurkan
  atomicity — gap bisa ditutup searcher lain dan kaki yang belum jalan
  menanggung risiko harga. TWAP bukan alat arb atomic. [R18]

## 5. Pencarian rute & kompetisi

### 5.1 Graf log-price / Bellman-Ford [R]

Token = node, pool = edge berarah dengan rate r (unit diterima per unit
diberi, sudah termasuk fee). Siklus profitabel ⟺ ∏r > 1 ⟺ Σ(−log r) < 0:
arb = siklus negatif pada bobot w = −log r, ditemukan Bellman-Ford O(VE).
Batasnya: rate di graf adalah rate marginal (ukuran → 0). Siklus negatif
menemukan *kandidat* gap; ia tidak memberi ukuran dan tidak menjamin
profit sesudah price impact + gas — kandidat wajib diteruskan ke §2.
[R19][R20]

### 5.2 Antar-DEX vs intra-DEX, multi-hop [R]

Deteksi arb jaringan CFMM adalah kasus khusus routing optimal konveks
(Angeris–Chitra–Evans 2022; algoritma dekomposisi Diamandis dkk. 2023,
termasuk aggregate CFMM seperti Uniswap v3). Selisih antar-venue tidak
dijaga router venue itu sendiri, sehingga antar-DEX/CEX-DEX secara
struktural lebih kaya gap daripada intra-DEX; CEX-DEX: harga CEX bergerak
dulu, pool tertinggal, arb menutupnya (nilai yang ditangkap = LVR yang
hilang dari LP). [R10][R11][R6]

### 5.3 Kompetisi/MEV & perlindungan [R]

Arb atomic adalah strategi searcher standar; gap yang terlihat publik
diperebutkan dalam blok yang sama. Perlindungan baku: private submission
(Flashbots Protect / MEV-Share / bundle eth_sendBundle) agar transaksi
tidak terlihat mempool publik, ambang profit in-contract (§3.3) agar
kalah lomba = revert bersih, dan simulasi bundle sebelum kirim. Tanpa
itu, yang tersisa untuk pengamat lambat adalah gap di bawah biaya
kompetisinya. [R12][R14][R17]

## 6. Prosedur pindai (wajib)

1. **Gap:** enumerasi pool venue target; kandidat dari siklus negatif
   log-price (§5.1) / pasangan sama antar pool, rate marginal sesudah fee.
2. **Kedalaman:** baca reserves V2 / L aktif + tick + saldo riil V3,
   decimals kedua token, fee tiap kaki — live, pin blok tercatat.
3. **Ukuran optimal:** bentuk tertutup §2.2 untuk V2–V2; numerik §2.4
   untuk campuran/V3/multi-kaki. Bukan ukuran sampel.
4. **Accounting bersih:** bersih(x*) = kotor − fee kaki − gas − tip −
   fee_flash. Plafon saldo pool kaki keluar dicek eksplisit.
5. **Keputusan:** bersih(x*) > margin → peluang; lanjut uji executor di
   fork meminjam x* dan mengeksekusi rute itu; profit fork → deploy +
   eksekusi mainnet atas persetujuan user. Bersih ≤ 0 di semua rute →
   kosong untuk ruang yang dipindai (sebutkan ruangnya: venue, rute,
   potret waktu), lanjut yield/chain berikut sesuai alur user.

## 7. §R bank dataset lokal

Query 2026-12-15 via `bank_query.py` di
`~/workspace/reference-datasets/huggingface/`:
- `arbitrage`: 452 hit (skyward 224, x23 192, msc 34, darkknight25 2).
  Relevan terpetakan: arb dari divergensi harga oracle/DEX dan mint 1:1
  multi-reserve (kelas gap antar-venue §5.2); stETH rebasing arb.
- `price impact`: 181 hit (skyward 108, x23 68). Relevan: kelas
  price-impact bookkeeping Gains Network — arah defensif, bukan metode arb.
- `slippage`: 2.391 hit (x23 1.096, skyward 1.004, msc 270,
  darkknight25 21). Kelas perlindungan amountOutMin (§1.1).
- `flash loan arbitrage`: 4 hit (x23). Relevan: Premia flash-loan arb
  attack, Frax two-block delay — atomicity sebagai permukaan serangan
  (§3), bukan sizing.
Dataset adalah pengarah hipotesis, bukan bukti metode; rumus di dokumen
ini bersumber §8 + penurunan terverifikasi §2.2.

## 8. Sumber (diakses 2026-12-15)

- [R1] Orca Crypto, "AMM Math: Constant Product, Ticks and Liquidity" —
  https://orcacrypto.io/learn/advanced/amm-math/
- [R2] Dan Holloran, "How Automated Market Makers Price Your Swap" —
  https://danholloran.me/posts/how-automated-market-makers-price-your-swap
- [R3] Syntaqx, "DEXs & AMMs" (price impact vs slippage, getAmountOut) —
  https://www.syntaqx.com/books/investing-and-digital-assets/dexs-and-amms
- [R4] Adams dkk., "Uniswap v3 Core" whitepaper, Mar 2021 —
  https://uniswap.org/whitepaper-v3.pdf
- [R5] MarketMaker.cc, "Uniswap v3 for Quants" (virtual reserves, Δ√P) —
  https://www.marketmaker.cc/blog/uniswap-v3-concentrated-liquidity-quants/
- [R6] BJF Trading Group, "CEX-DEX Arbitrage Explained: AMM Price Impact,
  Gas, MEV and Real Costs" (ukuran optimal Δy*, pita no-trade, LVR) —
  https://bjftradinggroup.com/cex-dex-arbitrage/
- [R7] "Arbitrage and the Stability of AMM Price Tracking", arXiv —
  https://arxiv.org/pdf/2605.06060
- [R8] Jeffrey Hartigan, "Deriving a Closed-Form Solution for Optimal DEX
  Arbitrage" — https://medium.com/@jeffreyhartigan/deriving-a-closed-form-solution-for-optimal-dex-arbitrage-b7c917bbe3e7
- [R9] HFT Arbitrage Platform, "DEX Arbitrage Explained" (contoh kerja
  gap 2% → ~$96) — https://hftarbitrageplatform.com/en/dex-arbitrage-explained/
- [R10] Angeris, Chitra, Evans, "Optimal Routing for Constant Function
  Market Makers", arXiv:2204.05238 (2022) — https://arxiv.org/pdf/2204.05238
- [R11] Diamandis, Resnick, Chitra, Angeris, "An Efficient Algorithm for
  Optimal Routing Through CFMMs" (2023) —
  https://angeris.github.io/papers/routing-algorithm.pdf
- [R12] JOVANA Education, "MEV: sandwich attacks, arbitrage, and the dark
  forest" (atomic arb + flash loan) — http://jovanaeducation.com/guides/bc-dfi-mev
- [R13] Rdin777, "Building an MEV-Protected WebSocket Arbitrage Scanner on
  Base" (Flashbots Protect, ambang MIN_PROFIT) —
  https://dev.to/rdin777/building-an-mev-protected-websocket-arbitrage-scanner-on-base-a-technical-deep-dive-1djn
- [R14] MEVDAO, "MEV Bot Ethereum GitHub: Best Open-Source Repos"
  (flashbots/simple-arbitrage, Paradigm Artemis) —
  https://mevdao.org/blog/mev-bot-ethereum-github-best-open-source-repos-2026
- [R15] Morpho Docs, "Flash Loans" —
  https://docs.morpho.org/learn/concepts/flashloans/
- [R16] Morpho Docs, "Blue" (flashLoan: fee zero, seluruh saldo kontrak) —
  https://docs.morpho.org/developers/contracts/blue/
- [R17] DeepWiki, "flashbots/simple-blind-arbitrage" (BlindBackrun,
  BlindBackrunFlashLoan) — https://deepwiki.com/flashbots/simple-blind-arbitrage
- [R18] Almgren–Chriss optimal execution (2001), ringkasan model —
  https://hftradingbook.com/execution/almgren-chriss dan
  https://crvscience.com/wiki/almgren-chriss-optimal-execution-model
- [R19] LeetQuant, "Graphs and Shortest Paths" (Bellman–Ford −log rates) —
  https://leetquant.org/learn/qd01-algorithms/graphs-and-shortest-paths
- [R20] Maarten Scholl, "The Complexity of Deterministic Arbitrage"
  (gain graph, siklus negatif) —
  https://www.maartenscholl.com/articles/arbitrage-cycles-in-currency-graphs.html

## 9. Yang masih asumsi [A]

- Profit cekung untuk semua rute campuran V3 multi-tick: benar per-range,
  globalnya diasumsikan untuk pencarian ternary; verifikasi per rute
  dengan kurva simulasi sebelum verdict.
- Gas konstan terhadap ukuran: benar dalam rentang wajar, gagal bila rute
  menyeberangi banyak tick (gas naik per tick).
- State pool saat eksekusi = state saat pindai: tidak pernah dijamin;
  yang menjaga modal adalah ambang revert §3.3, bukan asumsi ini.
- Kompetisi searcher di chain kecil (Morph/Pharos) rendah: belum terukur;
  jangan diasumsikan dari ketiadaan bukti.
