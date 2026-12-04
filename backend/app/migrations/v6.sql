CREATE TABLE exercises (
	id INTEGER NOT NULL,
	source_id VARCHAR(150),
	name VARCHAR(150) NOT NULL,
	muscle_group VARCHAR(50) NOT NULL,
	equipment VARCHAR(50),
	level VARCHAR(30),
	category VARCHAR(50),
	primary_muscles JSON NOT NULL,
	secondary_muscles JSON NOT NULL,
	instructions JSON NOT NULL,
	images JSON NOT NULL,
	PRIMARY KEY (id)
);
CREATE TABLE foods (
	id INTEGER NOT NULL,
	source VARCHAR(30) NOT NULL,
	source_id VARCHAR(100),
	owner_user_id INTEGER,
	name VARCHAR(250) NOT NULL,
	name_ar VARCHAR(250),
	calories FLOAT NOT NULL,
	protein_g FLOAT NOT NULL,
	carbs_g FLOAT NOT NULL,
	fat_g FLOAT NOT NULL,
	PRIMARY KEY (id),
	FOREIGN KEY(owner_user_id) REFERENCES users (id)
);
CREATE TABLE meal_logs (
	id INTEGER NOT NULL,
	user_id INTEGER NOT NULL,
	food_id INTEGER NOT NULL,
	quantity_g FLOAT NOT NULL,
	date DATE NOT NULL,
	meal_type VARCHAR(20),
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
	auth_version INTEGER DEFAULT '0' NOT NULL, display_name VARCHAR(100),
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
	is_pr BOOLEAN NOT NULL,
	rir INTEGER,
	set_type VARCHAR(20),
	technique_ok BOOLEAN,
	pain_reported BOOLEAN,
	PRIMARY KEY (id),
	FOREIGN KEY(session_id) REFERENCES workout_sessions (id),
	FOREIGN KEY(exercise_id) REFERENCES exercises (id)
);
CREATE INDEX ix_exercises_muscle_group ON exercises (muscle_group);
CREATE INDEX ix_exercises_name ON exercises (name);
CREATE UNIQUE INDEX ix_exercises_source_id ON exercises (source_id);
CREATE INDEX ix_foods_name ON foods (name);
CREATE INDEX ix_foods_owner_user_id ON foods (owner_user_id);
CREATE UNIQUE INDEX ix_foods_source_id ON foods (source_id);
CREATE INDEX ix_meal_logs_user_id ON meal_logs (user_id);
CREATE UNIQUE INDEX ix_users_email ON users (email);
CREATE INDEX ix_workout_sessions_user_id ON workout_sessions (user_id);
CREATE INDEX ix_workout_sets_exercise_id ON workout_sets (exercise_id);
CREATE INDEX ix_workout_sets_session_id ON workout_sets (session_id);
CREATE TABLE training_recommendations (
    id INTEGER NOT NULL,
    user_id INTEGER NOT NULL,
    exercise_id INTEGER NOT NULL,
    request_data JSON NOT NULL,
    decision_data JSON NOT NULL,
    created_at DATETIME NOT NULL,
    feedback VARCHAR(20),
    feedback_at DATETIME,
    PRIMARY KEY (id),
    FOREIGN KEY(user_id) REFERENCES users (id),
    FOREIGN KEY(exercise_id) REFERENCES exercises (id)
);
CREATE INDEX ix_training_recommendations_user_id ON training_recommendations (user_id);

CREATE TABLE password_reset_codes ( user_id INTEGER NOT NULL, digest VARCHAR(64) NOT NULL, expires_at INTEGER NOT NULL, attempts INTEGER NOT NULL, PRIMARY KEY (user_id), FOREIGN KEY(user_id) REFERENCES users (id) ON DELETE CASCADE );
CREATE TABLE password_reset_limits ( "key" VARCHAR(64) NOT NULL, expires_at INTEGER NOT NULL, count INTEGER NOT NULL, PRIMARY KEY ("key") );
CREATE INDEX ix_password_reset_limits_expires_at ON password_reset_limits (expires_at);

CREATE TABLE chat_conversations ( id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, user_id INTEGER NOT NULL, recommendation_id INTEGER, title VARCHAR(100) NOT NULL, created_at DATETIME NOT NULL, updated_at DATETIME NOT NULL, FOREIGN KEY(user_id) REFERENCES users (id), FOREIGN KEY(recommendation_id) REFERENCES training_recommendations (id) );
CREATE TABLE chat_messages ( id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT, conversation_id INTEGER NOT NULL, role VARCHAR(9) NOT NULL, content TEXT NOT NULL, is_mock BOOLEAN, created_at DATETIME NOT NULL, FOREIGN KEY(conversation_id) REFERENCES chat_conversations (id) ON DELETE CASCADE );
CREATE TABLE daily_recommendations ( user_id INTEGER NOT NULL, date DATE NOT NULL, kind VARCHAR(24) NOT NULL, PRIMARY KEY (user_id, date), FOREIGN KEY(user_id) REFERENCES users (id) );
CREATE INDEX ix_chat_conversations_user_activity ON chat_conversations (user_id, updated_at, id);
CREATE INDEX ix_chat_messages_conversation_id_id ON chat_messages (conversation_id, id);
