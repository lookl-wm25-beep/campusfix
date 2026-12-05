CREATE TABLE IF NOT EXISTS users (
  id uuid PRIMARY KEY,
  university_id text UNIQUE NOT NULL,
  email text UNIQUE NOT NULL CHECK (email = lower(email)),
  password_hash text NOT NULL,
  name text NOT NULL,
  role text NOT NULL CHECK (role IN ('student','staff')),
  phone text NOT NULL DEFAULT '',
  department text NOT NULL DEFAULT '',
  points integer NOT NULL DEFAULT 0 CHECK (points >= 0),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS sessions (
  token_hash text PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  expires_at timestamptz NOT NULL DEFAULT now() + interval '7 days'
);
CREATE INDEX IF NOT EXISTS sessions_user_idx ON sessions(user_id);
CREATE TABLE IF NOT EXISTS locations (
  id uuid PRIMARY KEY,
  name text NOT NULL UNIQUE,
  qr_code text NOT NULL UNIQUE
);
CREATE TABLE IF NOT EXISTS categories (
  id serial PRIMARY KEY,
  name text NOT NULL UNIQUE
);
CREATE TABLE IF NOT EXISTS reports (
  id serial PRIMARY KEY,
  student_id uuid NOT NULL REFERENCES users(id),
  assigned_staff_id uuid REFERENCES users(id),
  title text NOT NULL CHECK (length(title) BETWEEN 3 AND 120),
  category_id integer NOT NULL REFERENCES categories(id),
  location_id uuid NOT NULL REFERENCES locations(id),
  description text NOT NULL CHECK (length(description) BETWEEN 10 AND 4000),
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','in_progress','completed')),
  progress_notes text NOT NULL DEFAULT '',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  completed_at timestamptz,
  version integer NOT NULL DEFAULT 1,
  submission_key uuid NOT NULL UNIQUE,
  CHECK ((status = 'completed') = (completed_at IS NOT NULL))
);
CREATE INDEX IF NOT EXISTS reports_student_idx ON reports(student_id,created_at DESC);
CREATE INDEX IF NOT EXISTS reports_staff_idx ON reports(assigned_staff_id,status);
CREATE TABLE IF NOT EXISTS report_photos (
  report_id integer NOT NULL REFERENCES reports(id) ON DELETE CASCADE,
  kind text NOT NULL CHECK (kind IN ('student','before','after')),
  mime_type text NOT NULL CHECK (mime_type IN ('image/jpeg','image/png')),
  data bytea NOT NULL CHECK (octet_length(data) <= 5242880),
  PRIMARY KEY(report_id,kind)
);
CREATE TABLE IF NOT EXISTS report_history (
  id serial PRIMARY KEY,
  report_id integer NOT NULL REFERENCES reports(id),
  actor_id uuid NOT NULL REFERENCES users(id),
  status text NOT NULL,
  notes text NOT NULL DEFAULT '',
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS rewards (
  id serial PRIMARY KEY,
  merchant text NOT NULL,
  title text NOT NULL,
  cost integer NOT NULL CHECK (cost > 0),
  active boolean NOT NULL DEFAULT true,
  UNIQUE(merchant,title)
);
CREATE TABLE IF NOT EXISTS redemptions (
  id uuid PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES users(id),
  reward_id integer NOT NULL REFERENCES rewards(id),
  code text NOT NULL UNIQUE,
  points_spent integer NOT NULL,
  request_key uuid NOT NULL UNIQUE,
  redeemed_at timestamptz NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS point_transactions (
  id serial PRIMARY KEY,
  user_id uuid NOT NULL REFERENCES users(id),
  delta integer NOT NULL,
  report_id integer UNIQUE REFERENCES reports(id),
  redemption_id uuid UNIQUE REFERENCES redemptions(id),
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK ((report_id IS NOT NULL) <> (redemption_id IS NOT NULL))
);
