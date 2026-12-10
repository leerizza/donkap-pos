# Import products from Excel

Lainnya → "Impor produk dari Excel" (`/products/import`).

1. "Ambil template Excel" shares an empty .xlsx with the columns and a Petunjuk sheet.
2. "Pilih file .xlsx" reads the first sheet. Row 1 (first non-empty row) = column
   titles, matched ignoring case and spaces; unknown columns are listed and ignored.
3. Preview: counts of Baru / Diperbarui / Dilewati / Bermasalah, each problem row with
   its row number and reason, and the rows that will be saved.
4. "Impor N produk" asks for confirmation and saves everything in **one journal
   record**: all rows or none. A retry with the same screen adds nothing twice.

Columns: Nama Barang*, Barcode, Kategori, Harga Modal, Harga Jual*, Stok, Satuan,
Harga Grosir, Minimal Grosir.

Rules (`ImportPlan.build`):
- matched to an existing product by barcode (product or unit barcode); a row without
  barcode by exact name;
- matched rows are **skipped** unless "Perbarui produk yang sudah ada" is switched on;
  on update only filled-in cells change the product;
- new product with empty Stok = stock not counted; with Stok = tracked, the number is
  the opening balance in the stock history ("Impor Excel"); a changed stock on update
  is an adjustment movement;
- invalid: empty name, missing/zero Harga Jual (new product), non-numeric or negative
  numbers, decimal stock, barcode used twice in the file, name used twice without
  barcode, barcode belonging to another product's unit, grosir price/min given alone,
  min grosir < 2, grosir price ≥ harga jual;
- numbers: 15000, 15.000, 15,000, Rp 15.000.

Invalid rows are never saved; the rest can still be imported.
