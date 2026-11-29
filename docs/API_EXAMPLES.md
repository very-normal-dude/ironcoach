# IronCoach API: real examples

Every request and response below was produced by **running the real backend** (version 0.4) and copying what came back.
Names, units and shapes match `docs/openapi.json`, which stays the exact contract.
The numbers (food values, weights, dates such as 2026-11-28) are example data.

## The basics

| Topic | Rule |
|---|---|
| Server address | Start it with `uvicorn app.main:app --reload`. On a computer: `http://127.0.0.1:8000`. From the **Android emulator**: `http://10.0.2.2:8000`. From a **real phone**: start with `--host 0.0.0.0` and use the computer's address on the Wi-Fi |
| Format | JSON in and out, **except login** (form-encoded) |
| Login | `POST /auth/login` with `username` (the email) and `password`, as a form. Returns `access_token` |
| Every protected request | Header `Authorization: Bearer <access_token>`. The token lasts 24 hours |
| Names | `snake_case`, units inside the name (`weight_kg`, `quantity_g`, `protein_g`) |
| Dates | `YYYY-MM-DD` text |
| Food values | Always **per 100 g**. A meal's `nutrition` is already scaled |
| Empty lists | Days without data are simply missing. Treat missing as zero |
| Interactive docs | `http://127.0.0.1:8000/docs` while the server runs |

## Errors

Every error has the shape `{"detail": ...}`. For 401, 404, 409, 429, 502 and 504 the `detail` is text that is safe to show to the user.

| Code | Meaning | What the app should do |
|---|---|---|
| 401 | Not logged in, wrong password, or the token expired | Send the user to the login screen |
| 404 | Item does not exist (or belongs to someone else) | Show 'not found' |
| 409 | Email already registered | Tell the user to log in |
| 422 | The data sent is invalid | A programming or form mistake. `detail` is a list saying which field |
| 429 | AI daily allowance or provider quota used up | Show the `detail` text and let the user continue without AI |
| 502 / 504 | The AI provider failed or was too slow | Show a friendly message and offer to retry |

Real examples:

**401** `GET /workouts` without a token: `{"detail": "Not authenticated"}`

**401** wrong password at login: `{"detail": "Incorrect email or password"}`

**404** `POST /meals` with an unknown `food_id`: `{"detail": "Food not found"}`

**409** registering the same email twice: `{"detail": "Email already registered"}`

**422** `POST /workouts` with `reps: 99`:
```json
{
  "detail": [
    {
      "type": "less_than_equal",
      "loc": [
        "body",
        "sets",
        0,
        "reps"
      ],
      "msg": "Input should be less than or equal to 30",
      "input": 99,
      "ctx": {
        "le": 30
      }
    }
  ]
}
```

**429** AI allowance used up (here the limit was set to 1 request):
```json
{
  "detail": "Daily AI limit reached (1 requests). Please try again tomorrow."
}
```

## AI demo mode

Until an AI provider is configured on the server, `/advice` and `/chat` still answer, but with `"is_mock": true`.
**Show such answers as a demo, not as real advice.**

`POST /advice` returns `200`:
```json
{
  "summary": {
    "...": "same shape as above"
  },
  "advice": "MOCK ADVICE: You trained 2 time(s) in the last 14 days. Keep progressive overload in mind: add a little weight or a rep when sets feel easy. (Demo text: the AI provider is not connected yet.)",
  "is_mock": true
}
```

`POST /chat` returns `200`:
```json
{
  "reply": "MOCK REPLY: The AI chat is not connected yet. This is demo text, not real advice.",
  "is_mock": true
}
```

## Endpoint examples (in the order an app uses them)

### POST /auth/register

Creates the account. Password must be 8 to 64 characters. The email is stored in lower case.

**Request**

Body (JSON):
```json
{
  "email": "nour@example.com",
  "password": "password123"
}
```

**Response** `201`

```json
{
  "id": 1,
  "email": "nour@example.com",
  "weight_kg": null,
  "height_cm": null,
  "age": null,
  "goal": null
}
```

### POST /auth/login

**Form-encoded, not JSON.** The field is called `username` but it holds the email. The token is valid for 24 hours.

**Request**

Body (form-encoded, NOT JSON): `username=nour@example.com&password=password123`

**Response** `200`

```json
{
  "access_token": "eyJhbGciOiJIUzI1NiIsInR5...(long text)",
  "token_type": "bearer"
}
```

### GET /auth/me

**Request**

Header: `Authorization: Bearer <access_token>`

**Response** `200`

```json
{
  "id": 1,
  "email": "nour@example.com",
  "weight_kg": null,
  "height_cm": null,
  "age": null,
  "goal": null
}
```

### PATCH /auth/me

Send only the fields you want to change. `goal` is free text for now.

**Request**

Header: `Authorization: Bearer <access_token>`

Body (JSON):
```json
{
  "weight_kg": 82.5,
  "height_cm": 180,
  "age": 24,
  "goal": "build_muscle"
}
```

**Response** `200`

```json
{
  "id": 1,
  "email": "nour@example.com",
  "weight_kg": 82.5,
  "height_cm": 180.0,
  "age": 24,
  "goal": "build_muscle"
}
```

### GET /exercises?q=Barbell Bench Press&limit=2

No login needed. Other filters: `muscle` (e.g. `chest`), `equipment` (e.g. `barbell`), `offset`. `limit` is 1 to 200 (default 50). The list is the SHORT version.

**Response** `200`

```json
[
  {
    "id": 44,
    "name": "Barbell Bench Press - Medium Grip",
    "muscle_group": "chest",
    "equipment": "barbell",
    "level": "beginner",
    "category": "strength",
    "thumbnail_url": "https://raw.githubusercontent.com/yuhonas/free-exercise-db/main/exercises/Barbell_Bench_Press_-_Medium_Grip/0.jpg"
  },
  {
    "id": 171,
    "name": "Close-Grip Barbell Bench Press",
    "muscle_group": "triceps",
    "equipment": "barbell",
    "level": "beginner",
    "category": "strength",
    "thumbnail_url": "https://raw.githubusercontent.com/yuhonas/free-exercise-db/main/exercises/Close-Grip_Barbell_Bench_Press/0.jpg"
  }
]
```

### GET /exercises/44

The full version. Instructions and image lists are shortened here with `...`.

**Response** `200`

```json
{
  "id": 44,
  "name": "Barbell Bench Press - Medium Grip",
  "muscle_group": "chest",
  "equipment": "barbell",
  "level": "beginner",
  "category": "strength",
  "source_id": "Barbell_Bench_Press_-_Medium_Grip",
  "primary_muscles": [
    "chest"
  ],
  "secondary_muscles": [
    "shoulders",
    "triceps"
  ],
  "instructions": [
    "Lie back on a flat bench. Using a medium width grip (a grip that creates a 90-degree angle in the middle of the movement between the forearms and the upper arms), lift the bar from the rack and hold it straight over you with your arms locked. This will be your starting position.",
    "From the starting position, breathe in and begin coming down slowly until the bar touches your middle chest.",
    "..."
  ],
  "thumbnail_url": "https://raw.githubusercontent.com/yuhonas/free-exercise-db/main/exercises/Barbell_Bench_Press_-_Medium_Grip/0.jpg",
  "image_urls": [
    "https://raw.githubusercontent.com/yuhonas/free-exercise-db/main/exercises/Barbell_Bench_Press_-_Medium_Grip/0.jpg",
    "https://raw.githubusercontent.com/yuhonas/free-exercise-db/main/exercises/Barbell_Bench_Press_-_Medium_Grip/1.jpg",
    "..."
  ]
}
```

### POST /workouts

Reps must be 1 to 30. `date` is optional (`YYYY-MM-DD`, default today). `estimated_1rm_kg` is calculated by the server. `is_pr` is `false` the very first time you do an exercise.

**Request**

Header: `Authorization: Bearer <access_token>`

Body (JSON):
```json
{
  "notes": "Chest day",
  "sets": [
    {
      "exercise_id": 44,
      "weight_kg": 80,
      "reps": 8
    },
    {
      "exercise_id": 44,
      "weight_kg": 80,
      "reps": 6
    }
  ]
}
```

**Response** `201`

```json
{
  "id": 1,
  "date": "2026-11-28",
  "notes": "Chest day",
  "sets": [
    {
      "id": 1,
      "exercise_id": 44,
      "weight_kg": 80.0,
      "reps": 8,
      "estimated_1rm_kg": 101.3,
      "is_pr": false
    },
    {
      "id": 2,
      "exercise_id": 44,
      "weight_kg": 80.0,
      "reps": 6,
      "estimated_1rm_kg": 96.0,
      "is_pr": false
    }
  ]
}
```

### POST /workouts (a heavier second workout)

`is_pr` is `true` because the estimated 1RM beats your previous best for this exercise.

**Request**

Header: `Authorization: Bearer <access_token>`

Body (JSON):
```json
{
  "sets": [
    {
      "exercise_id": 44,
      "weight_kg": 85,
      "reps": 8
    }
  ]
}
```

**Response** `201`

```json
{
  "id": 2,
  "date": "2026-11-28",
  "notes": null,
  "sets": [
    {
      "id": 3,
      "exercise_id": 44,
      "weight_kg": 85.0,
      "reps": 8,
      "estimated_1rm_kg": 107.7,
      "is_pr": true
    }
  ]
}
```

### GET /workouts?limit=1

Newest first. `limit` is 1 to 200 (default 30).

**Request**

Header: `Authorization: Bearer <access_token>`

**Response** `200`

```json
[
  {
    "id": 2,
    "date": "2026-11-28",
    "notes": null,
    "sets": [
      {
        "id": 3,
        "exercise_id": 44,
        "weight_kg": 85.0,
        "reps": 8,
        "estimated_1rm_kg": 107.7,
        "is_pr": true
      }
    ]
  }
]
```

### GET /exercises/44/last-session

Use it to pre-fill the workout form. `{"date": null, "sets": []}` when the user never did this exercise.

**Request**

Header: `Authorization: Bearer <access_token>`

**Response** `200`

```json
{
  "date": "2026-11-28",
  "sets": [
    {
      "weight_kg": 85.0,
      "reps": 8
    }
  ]
}
```

### GET /exercises/44/progress

Best estimated 1RM per day. This is the data for the progress chart.

**Request**

Header: `Authorization: Bearer <access_token>`

**Response** `200`

```json
[
  {
    "date": "2026-11-28",
    "best_estimated_1rm_kg": 107.7
  }
]
```

### GET /tools/1rm?weight_kg=100&reps=10&formula=epley

No login needed. `formula` is `epley` (default) or `brzycki`.

**Response** `200`

```json
{
  "weight_kg": 100.0,
  "reps": 10,
  "formula": "epley",
  "estimated_1rm_kg": 133.3
}
```

### POST /foods

Adds a private food. **All values are per 100 g.** Only this user can see and log it. (The numbers here are example values.)

**Request**

Header: `Authorization: Bearer <access_token>`

Body (JSON):
```json
{
  "name": "Example chicken breast, cooked",
  "name_ar": "صدر دجاج مطبوخ (مثال)",
  "calories": 165,
  "protein_g": 31,
  "carbs_g": 0,
  "fat_g": 3.6
}
```

**Response** `201`

```json
{
  "id": 1,
  "name": "Example chicken breast, cooked",
  "name_ar": "صدر دجاج مطبوخ (مثال)",
  "calories": 165.0,
  "protein_g": 31.0,
  "carbs_g": 0.0,
  "fat_g": 3.6,
  "source": "user"
}
```

### GET /foods?q=chicken&limit=5

Login needed. Every word must match the English or Arabic name. Foods the user logs most come first. With no `q` you get the user's frequent foods. `limit` is 1 to 100 (default 30).

**Request**

Header: `Authorization: Bearer <access_token>`

**Response** `200`

```json
[
  {
    "id": 1,
    "name": "Example chicken breast, cooked",
    "name_ar": "صدر دجاج مطبوخ (مثال)",
    "calories": 165.0,
    "protein_g": 31.0,
    "carbs_g": 0.0,
    "fat_g": 3.6,
    "source": "user"
  }
]
```

### GET /foods/1

**Request**

Header: `Authorization: Bearer <access_token>`

**Response** `200`

```json
{
  "id": 1,
  "name": "Example chicken breast, cooked",
  "name_ar": "صدر دجاج مطبوخ (مثال)",
  "calories": 165.0,
  "protein_g": 31.0,
  "carbs_g": 0.0,
  "fat_g": 3.6,
  "source": "user"
}
```

### POST /meals

`quantity_g` is more than 0 and at most 5000. `meal_type` is `breakfast`, `lunch`, `dinner`, `snack` or omitted. `date` is optional. **`nutrition` is already scaled to the amount eaten (here 200 g), so do not multiply again.**

**Request**

Header: `Authorization: Bearer <access_token>`

Body (JSON):
```json
{
  "food_id": 1,
  "quantity_g": 200,
  "meal_type": "lunch"
}
```

**Response** `201`

```json
{
  "id": 1,
  "date": "2026-11-28",
  "meal_type": "lunch",
  "quantity_g": 200.0,
  "food": {
    "id": 1,
    "name": "Example chicken breast, cooked",
    "name_ar": "صدر دجاج مطبوخ (مثال)",
    "calories": 165.0,
    "protein_g": 31.0,
    "carbs_g": 0.0,
    "fat_g": 3.6,
    "source": "user"
  },
  "nutrition": {
    "calories": 330.0,
    "protein_g": 62.0,
    "carbs_g": 0.0,
    "fat_g": 7.2
  }
}
```

### GET /meals

One day (`?date=YYYY-MM-DD`, default today) with the totals. This is the 'Today' screen.

**Request**

Header: `Authorization: Bearer <access_token>`

**Response** `200`

```json
{
  "date": "2026-11-28",
  "totals": {
    "calories": 525.0,
    "protein_g": 66.1,
    "carbs_g": 42.0,
    "fat_g": 7.6
  },
  "entries": [
    {
      "id": 1,
      "date": "2026-11-28",
      "meal_type": "lunch",
      "quantity_g": 200.0,
      "food": {
        "id": 1,
        "name": "Example chicken breast, cooked",
        "name_ar": "صدر دجاج مطبوخ (مثال)",
        "calories": 165.0,
        "protein_g": 31.0,
        "carbs_g": 0.0,
        "fat_g": 3.6,
        "source": "user"
      },
      "nutrition": {
        "calories": 330.0,
        "protein_g": 62.0,
        "carbs_g": 0.0,
        "fat_g": 7.2
      }
    },
    {
      "id": 2,
      "date": "2026-11-28",
      "meal_type": "dinner",
      "quantity_g": 150.0,
      "food": {
        "id": 2,
        "name": "Example rice, cooked",
        "name_ar": null,
        "calories": 130.0,
        "protein_g": 2.7,
        "carbs_g": 28.0,
        "fat_g": 0.3,
        "source": "user"
      },
      "nutrition": {
        "calories": 195.0,
        "protein_g": 4.1,
        "carbs_g": 42.0,
        "fat_g": 0.4
      }
    }
  ]
}
```

### GET /stats/activity?days=30

One row per day with training. Missing days mean zero. `days` is 1 to 730 (default 365). For a heatmap.

**Request**

Header: `Authorization: Bearer <access_token>`

**Response** `200`

```json
[
  {
    "date": "2026-11-28",
    "workouts": 2,
    "sets": 3,
    "volume_kg": 1800.0
  }
]
```

### GET /stats/muscle-volume?days=7

Most trained first. `days` is 1 to 90 (default 7).

**Request**

Header: `Authorization: Bearer <access_token>`

**Response** `200`

```json
[
  {
    "muscle_group": "chest",
    "sets": 3,
    "volume_kg": 1800.0
  }
]
```

### GET /stats/nutrition?days=7

One row per day with meals. Missing days mean zero. `days` is 1 to 90 (default 7).

**Request**

Header: `Authorization: Bearer <access_token>`

**Response** `200`

```json
[
  {
    "date": "2026-11-28",
    "calories": 525.0,
    "protein_g": 66.1,
    "carbs_g": 42.0,
    "fat_g": 7.6,
    "meals": 2
  }
]
```

### POST /advice?lang=en

`lang` is `en` (default) or `ar`. `is_mock: false` means a real AI provider answered. `summary` is exactly what the AI was given: no email, no name.

**Request**

Header: `Authorization: Bearer <access_token>`

**Response** `200`

```json
{
  "summary": {
    "goal": "build_muscle",
    "weight_kg": 82.5,
    "age": 24,
    "period_days": 14,
    "workouts_completed": 2,
    "total_sets": 3,
    "best_estimated_1rm_kg": {
      "Barbell Bench Press - Medium Grip": 107.7
    },
    "sets_per_muscle_group": {
      "chest": 3
    },
    "nutrition": {
      "days_with_meals_logged": 1,
      "avg_daily_calories": 525.0,
      "avg_daily_protein_g": 66.1
    }
  },
  "advice": "Example reply from the AI model.",
  "is_mock": false
}
```

### POST /chat?lang=auto

`lang` is `auto` (default), `en` or `ar`. The server does not remember the conversation: **the app stores it** and sends the earlier turns in `history`, oldest first (roles `user` / `assistant`, up to 20, the last 10 are used). Each message is 1 to 1000 characters.

**Request**

Header: `Authorization: Bearer <access_token>`

Body (JSON):
```json
{
  "message": "How many sets should I do for chest?",
  "history": [
    {
      "role": "user",
      "content": "Hi"
    },
    {
      "role": "assistant",
      "content": "Hello! How can I help?"
    }
  ]
}
```

**Response** `200`

```json
{
  "reply": "Example reply from the AI model.",
  "is_mock": false
}
```

## Starting sketch for Flutter (written by hand, NOT compiled or tested here)

```dart
// Dio login: the body is FORM data, not JSON.
final response = await dio.post(
  '/auth/login',
  data: {'username': email, 'password': password},
  options: Options(contentType: Headers.formUrlEncodedContentType),
);
final token = response.data['access_token'] as String;

// Every later request:
dio.options.headers['Authorization'] = 'Bearer $token';

// Map snake_case JSON to camelCase Dart fields in fromJson, for example:
// estimated1rmKg: json['estimated_1rm_kg'], isPr: json['is_pr'], proteinG: json['protein_g']
```
