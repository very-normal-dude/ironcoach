CREATE TABLE bodyweight_measurements (
    id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
    user_id INTEGER NOT NULL,
    date DATE NOT NULL,
    weight_kg FLOAT NOT NULL,
    CHECK (weight_kg > 0 AND weight_kg <= 500),
    UNIQUE (user_id, date, weight_kg),
    FOREIGN KEY(user_id) REFERENCES users (id)
);

CREATE TABLE bodyweight_imports (
    user_id INTEGER NOT NULL,
    source_id VARCHAR(100) NOT NULL,
    PRIMARY KEY (user_id, source_id),
    FOREIGN KEY(user_id) REFERENCES users (id)
);

CREATE TABLE nutrition_day_confirmations (
    user_id INTEGER NOT NULL,
    date DATE NOT NULL,
    status VARCHAR(10) NOT NULL,
    meal_revision VARCHAR(64) NOT NULL,
    PRIMARY KEY (user_id, date),
    CHECK (status IN ('complete', 'incomplete')),
    FOREIGN KEY(user_id) REFERENCES users (id)
);
