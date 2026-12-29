# Stew Pot Cloudflare Deployment (`stewpot.app`)

Zero-cost, zero-user-data edge backend for Android, iOS, and Web.

## One-Time Setup (~5 Minutes)

1. **Create D1 database & R2 bucket:**
   ```bash
   npx wrangler login
   npx wrangler d1 create stewpot-recipes
   npx wrangler r2 bucket create stewpot-catalog
   ```
   Copy the returned `database_id` into `wrangler.toml`.

2. **Apply the D1 FTS5 schema:**
   ```bash
   npx wrangler d1 execute stewpot-recipes --remote --file schema.sql
   ```

3. **Bind custom domains in Cloudflare Dashboard:**
   - R2 bucket `stewpot-catalog` → Custom Domain: `catalog.stewpot.app`
   - Worker `stewpot-edge` → Routes on `stewpot.app`:
     - `stewpot.app/r/*`
     - `stewpot.app/api/*`
     - `stewpot.app/.well-known/*`
     - `stewpot.app/privacy`
     - `stewpot.app/support`
   - Cloudflare Pages (Flutter Web build `build/web`) → Custom Domain: `stewpot.app`

4. **Deploy the Worker:**
   ```bash
   npx wrangler deploy
   ```

5. **Enable Daily Auto-Sync on GitHub:**
   Add `CLOUDFLARE_API_TOKEN` and `CLOUDFLARE_ACCOUNT_ID` as repository secrets in GitHub, then trigger `.github/workflows/sync-catalog.yml`.
