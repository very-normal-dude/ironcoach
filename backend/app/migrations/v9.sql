CREATE TABLE nutrition_recommendations (
	id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
	user_id INTEGER NOT NULL,
	receipt_id VARCHAR(32) NOT NULL,
	expires_at INTEGER NOT NULL,
	previewed_at DATETIME NOT NULL,
	created_at DATETIME NOT NULL,
	snapshot JSON,
	feedback VARCHAR(10),
	feedback_at DATETIME,
	UNIQUE (user_id, receipt_id),
	CHECK (feedback IN ('accepted', 'rejected')),
	FOREIGN KEY(user_id) REFERENCES users (id)
);

CREATE INDEX ix_nutrition_recommendations_user_id ON nutrition_recommendations (user_id, id);
