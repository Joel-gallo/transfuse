-- One row for each day, version, system and kind of first check. There is nothing about people here.
CREATE TABLE IF NOT EXISTS checks (
  day TEXT NOT NULL,
  version TEXT NOT NULL,
  system TEXT NOT NULL,
  first TEXT NOT NULL,
  n INTEGER NOT NULL,
  PRIMARY KEY (day, version, system, first)
);

-- How many requests all apps together sent, by the day they were reported.
CREATE TABLE IF NOT EXISTS requests (
  day TEXT NOT NULL,
  system TEXT NOT NULL,
  n INTEGER NOT NULL,
  PRIMARY KEY (day, system)
);
