SET search_path TO gmaps;

ALTER TABLE traffic_readings RENAME TO traffic_readings_old;

CREATE TABLE traffic_readings (
    reading_id          BIGINT      NOT NULL,
    segment_id          INT         NOT NULL,
    recorded_at         TIMESTAMPTZ NOT NULL,
    avg_speed_kmph      NUMERIC(5,2) NOT NULL,
    congestion_level    VARCHAR(20) NOT NULL,
    CONSTRAINT chk_traffic_speed CHECK (avg_speed_kmph >= 0),
    CONSTRAINT chk_traffic_congestion CHECK (
        congestion_level IN ('LOW', 'MODERATE', 'HEAVY', 'STANDSTILL')
    )
) PARTITION BY RANGE (recorded_at);

CREATE TABLE traffic_readings_2025 PARTITION OF traffic_readings
    FOR VALUES FROM ('2025-01-01') TO ('2026-01-01');

CREATE TABLE traffic_readings_2026_q1 PARTITION OF traffic_readings
    FOR VALUES FROM ('2026-01-01') TO ('2026-04-01');

CREATE TABLE traffic_readings_2026_q2 PARTITION OF traffic_readings
    FOR VALUES FROM ('2026-04-01') TO ('2026-07-01');

CREATE TABLE traffic_readings_2026_q3 PARTITION OF traffic_readings
    FOR VALUES FROM ('2026-07-01') TO ('2026-10-01');

CREATE TABLE traffic_readings_2026_q4 PARTITION OF traffic_readings
    FOR VALUES FROM ('2026-10-01') TO ('2027-01-01');

CREATE TABLE traffic_readings_future PARTITION OF traffic_readings
    FOR VALUES FROM ('2027-01-01') TO ('2030-01-01');

INSERT INTO traffic_readings SELECT * FROM traffic_readings_old;

DROP TABLE traffic_readings_old;

ALTER TABLE traffic_readings ADD PRIMARY KEY (reading_id, recorded_at);
ALTER TABLE traffic_readings ADD CONSTRAINT uq_traffic_segment_recorded
    UNIQUE (segment_id, recorded_at);
ALTER TABLE traffic_readings ADD CONSTRAINT fk_traffic_segment
    FOREIGN KEY (segment_id) REFERENCES road_segments(segment_id)
    ON DELETE CASCADE ON UPDATE CASCADE;

CREATE INDEX idx_tr_congestion_recorded ON traffic_readings (congestion_level, recorded_at DESC);

ALTER TABLE navigation_sessions RENAME TO navigation_sessions_old;

CREATE TABLE navigation_sessions (
    session_id      BIGINT      NOT NULL,
    user_id         INT,
    origin_place_id INT,
    origin_lat      NUMERIC(9,6) NOT NULL,
    origin_lng      NUMERIC(9,6) NOT NULL,
    dest_place_id   INT         NOT NULL,
    travel_mode     VARCHAR(20) NOT NULL,
    started_at      TIMESTAMPTZ NOT NULL,
    distance_km     NUMERIC(6,2) NOT NULL,
    eta_minutes     INT         NOT NULL,
    actual_minutes  INT,
    rerouted_count  INT         NOT NULL DEFAULT 0,
    status          VARCHAR(20) NOT NULL,
    CONSTRAINT chk_nav_coords CHECK (
        origin_lat BETWEEN -90.0 AND 90.0 AND
        origin_lng BETWEEN -180.0 AND 180.0
    ),
    CONSTRAINT chk_nav_travel_mode CHECK (
        travel_mode IN ('DRIVE', 'TRANSIT', 'TWO_WHEELER', 'WALK')
    ),
    CONSTRAINT chk_nav_status CHECK (
        status IN ('CANCELLED', 'COMPLETED', 'IN_PROGRESS')
    ),
    CONSTRAINT chk_nav_status_completion CHECK (
        (status = 'COMPLETED' AND actual_minutes IS NOT NULL AND actual_minutes > 0) OR
        (status IN ('IN_PROGRESS', 'CANCELLED') AND actual_minutes IS NULL)
    ),
    CONSTRAINT chk_nav_metrics CHECK (
        distance_km >= 0 AND
        eta_minutes >= 0 AND
        rerouted_count >= 0
    )
) PARTITION BY RANGE (started_at);

CREATE TABLE navigation_sessions_2025 PARTITION OF navigation_sessions
    FOR VALUES FROM ('2025-01-01') TO ('2026-01-01');

CREATE TABLE navigation_sessions_2026_h1 PARTITION OF navigation_sessions
    FOR VALUES FROM ('2026-01-01') TO ('2026-07-01');

CREATE TABLE navigation_sessions_2026_h2 PARTITION OF navigation_sessions
    FOR VALUES FROM ('2026-07-01') TO ('2027-01-01');

CREATE TABLE navigation_sessions_future PARTITION OF navigation_sessions
    FOR VALUES FROM ('2027-01-01') TO ('2030-01-01');

INSERT INTO navigation_sessions SELECT * FROM navigation_sessions_old;

DROP TABLE navigation_sessions_old;

ALTER TABLE navigation_sessions ADD PRIMARY KEY (session_id, started_at);
ALTER TABLE navigation_sessions ADD CONSTRAINT fk_nav_user
    FOREIGN KEY (user_id) REFERENCES users(user_id)
    ON DELETE SET NULL ON UPDATE CASCADE;
ALTER TABLE navigation_sessions ADD CONSTRAINT fk_nav_origin
    FOREIGN KEY (origin_place_id) REFERENCES places(place_id)
    ON DELETE SET NULL ON UPDATE CASCADE;
ALTER TABLE navigation_sessions ADD CONSTRAINT fk_nav_dest
    FOREIGN KEY (dest_place_id) REFERENCES places(place_id)
    ON DELETE RESTRICT ON UPDATE CASCADE;

CREATE INDEX idx_nav_started_at    ON navigation_sessions (started_at);
CREATE INDEX idx_nav_dest_place_id ON navigation_sessions (dest_place_id);
CREATE INDEX idx_nav_origin_place_id ON navigation_sessions (origin_place_id);
CREATE INDEX idx_nav_status_started ON navigation_sessions (status, started_at)
    WHERE status = 'COMPLETED';
