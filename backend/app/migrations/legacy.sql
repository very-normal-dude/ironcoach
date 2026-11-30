CREATE TABLE exercises (
	id INTEGER NOT NULL,
	name VARCHAR(100) NOT NULL,
	muscle_group VARCHAR(50) NOT NULL,
	PRIMARY KEY (id),
	UNIQUE (name)
);
CREATE TABLE foods (
	id INTEGER NOT NULL,
	name VARCHAR(150) NOT NULL,
	calories FLOAT NOT NULL,
	protein_g FLOAT NOT NULL,
	carbs_g FLOAT NOT NULL,
	fat_g FLOAT NOT NULL,
	PRIMARY KEY (id)
);
CREATE TABLE meal_logs (
	id INTEGER NOT NULL,
	user_id INTEGER NOT NULL,
	food_id INTEGER NOT NULL,
	quantity_g FLOAT NOT NULL,
	date DATE NOT NULL,
	PRIMARY KEY (id),
	FOREIGN KEY(user_id) REFERENCES users (id),
	FOREIGN KEY(food_id) REFERENCES foods (id)
);
CREATE TABLE users (
	id INTEGER NOT NULL,
	email VARCHAR(255) NOT NULL,
	password_hash VARCHAR(255) NOT NULL,
	weight_kg FLOAT,
	height_cm FLOAT,
	age INTEGER,
	goal VARCHAR(100),
	created_at DATETIME NOT NULL,
	PRIMARY KEY (id)
);
CREATE TABLE workout_sessions (
	id INTEGER NOT NULL,
	user_id INTEGER NOT NULL,
	date DATE NOT NULL,
	notes VARCHAR(500),
	PRIMARY KEY (id),
	FOREIGN KEY(user_id) REFERENCES users (id)
);
CREATE TABLE workout_sets (
	id INTEGER NOT NULL,
	session_id INTEGER NOT NULL,
	exercise_id INTEGER NOT NULL,
	weight_kg FLOAT NOT NULL,
	reps INTEGER NOT NULL,
	estimated_1rm_kg FLOAT NOT NULL,
	PRIMARY KEY (id),
	FOREIGN KEY(session_id) REFERENCES workout_sessions (id),
	FOREIGN KEY(exercise_id) REFERENCES exercises (id)
);
CREATE INDEX ix_foods_name ON foods (name);
CREATE INDEX ix_meal_logs_user_id ON meal_logs (user_id);
CREATE UNIQUE INDEX ix_users_email ON users (email);
CREATE INDEX ix_workout_sessions_user_id ON workout_sessions (user_id);
CREATE INDEX ix_workout_sets_exercise_id ON workout_sets (exercise_id);
CREATE INDEX ix_workout_sets_session_id ON workout_sets (session_id);
