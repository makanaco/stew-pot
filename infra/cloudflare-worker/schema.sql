-- Stew Pot Edge Database Schema (Cloudflare D1 / SQLite FTS5)
-- Stores ONLY public recipes and anonymous shared recipe links.
-- Zero user accounts, zero profiles, zero personal data.

CREATE TABLE IF NOT EXISTS recipes (
  id TEXT PRIMARY KEY,
  title TEXT NOT NULL,
  description TEXT NOT NULL DEFAULT '',
  source_name TEXT NOT NULL DEFAULT 'Stew Pot',
  source_url TEXT NOT NULL DEFAULT '',
  image_url TEXT NOT NULL DEFAULT '',
  tags_text TEXT NOT NULL DEFAULT '',
  ingredients_text TEXT NOT NULL DEFAULT '',
  calories REAL NOT NULL DEFAULT 0,
  total_minutes INTEGER NOT NULL DEFAULT 0,
  payload_json TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE VIRTUAL TABLE IF NOT EXISTS recipes_fts USING fts5(
  title,
  description,
  ingredients_text,
  tags_text,
  content='recipes',
  content_rowid='rowid'
);

CREATE TRIGGER IF NOT EXISTS recipes_ai AFTER INSERT ON recipes BEGIN
  INSERT INTO recipes_fts(rowid, title, description, ingredients_text, tags_text)
  VALUES (new.rowid, new.title, new.description, new.ingredients_text, new.tags_text);
END;

CREATE TRIGGER IF NOT EXISTS recipes_ad AFTER DELETE ON recipes BEGIN
  INSERT INTO recipes_fts(recipes_fts, rowid, title, description, ingredients_text, tags_text)
  VALUES ('delete', old.rowid, old.title, old.description, old.ingredients_text, old.tags_text);
END;

CREATE TRIGGER IF NOT EXISTS recipes_au AFTER UPDATE ON recipes BEGIN
  INSERT INTO recipes_fts(recipes_fts, rowid, title, description, ingredients_text, tags_text)
  VALUES ('delete', old.rowid, old.title, old.description, old.ingredients_text, old.tags_text);
  INSERT INTO recipes_fts(rowid, title, description, ingredients_text, tags_text)
  VALUES (new.rowid, new.title, new.description, new.ingredients_text, new.tags_text);
END;

-- Inverted indexes for stateless pantry matching, ingredient browsing, slots, and tags
CREATE TABLE IF NOT EXISTS recipe_ingredients (
  recipe_id TEXT NOT NULL,
  ingredient_key TEXT NOT NULL,
  optional INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (recipe_id, ingredient_key)
);
CREATE INDEX IF NOT EXISTS idx_d1_recipe_ingredients_key
  ON recipe_ingredients(ingredient_key);

CREATE TABLE IF NOT EXISTS recipe_slots (
  recipe_id TEXT NOT NULL,
  slot TEXT NOT NULL,
  PRIMARY KEY (recipe_id, slot)
);
CREATE INDEX IF NOT EXISTS idx_d1_recipe_slots_slot
  ON recipe_slots(slot);

CREATE TABLE IF NOT EXISTS recipe_tags (
  recipe_id TEXT NOT NULL,
  tag TEXT NOT NULL,
  PRIMARY KEY (recipe_id, tag)
);
CREATE INDEX IF NOT EXISTS idx_d1_recipe_tags_tag
  ON recipe_tags(tag);

CREATE TABLE IF NOT EXISTS shared_recipes (
  id TEXT PRIMARY KEY,
  title TEXT NOT NULL,
  image_url TEXT NOT NULL DEFAULT '',
  source_url TEXT NOT NULL DEFAULT '',
  payload_json TEXT NOT NULL,
  created_at TEXT NOT NULL,
  hidden INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS recipe_reports (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  recipe_id TEXT NOT NULL,
  reason TEXT NOT NULL DEFAULT 'inappropriate',
  created_at TEXT NOT NULL
);
