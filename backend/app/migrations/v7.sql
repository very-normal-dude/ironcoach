ALTER TABLE users ADD COLUMN water_goal_ml INTEGER DEFAULT '2000' NOT NULL;

CREATE TABLE water_entries (
    id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    user_id INTEGER NOT NULL,
    date DATE NOT NULL,
    amount_ml INTEGER NOT NULL,
    CHECK (amount_ml BETWEEN 1 AND 5000),
    FOREIGN KEY(user_id) REFERENCES users (id)
);

CREATE INDEX ix_water_entries_user_date ON water_entries (user_id, date, id);
