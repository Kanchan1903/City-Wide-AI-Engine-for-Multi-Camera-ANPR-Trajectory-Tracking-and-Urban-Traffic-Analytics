-- Create extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS postgis;

-- Enum Types (aligned with backend/models/all_models.py)
DO $$ BEGIN
    CREATE TYPE user_role AS ENUM ('ADMIN', 'TRAFFIC_OFFICER', 'ANALYST', 'VIEWER');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE camera_status AS ENUM ('ONLINE', 'OFFLINE', 'DEGRADED');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE vehicle_type AS ENUM ('car', 'bike', 'bus', 'truck', 'other');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE confidence_level AS ENUM ('HIGH', 'MEDIUM', 'LOW');
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

DO $$ BEGIN
    CREATE TYPE alert_type AS ENUM (
        'BLACKLIST',
        'LOW_CONFIDENCE',
        'ROUTE_ANOMALY',
        'CAMERA_OFFLINE',
        'CAMERA_DEGRADED',
        'CONGESTION',
        'TRAFFIC_ANOMALY'
    );
EXCEPTION WHEN duplicate_object THEN NULL; END $$;

-- 1. Users Table
CREATE TABLE IF NOT EXISTS users (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    username VARCHAR(50) UNIQUE NOT NULL,
    hashed_password VARCHAR(255) NOT NULL,
    role user_role NOT NULL DEFAULT 'VIEWER',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    last_login TIMESTAMP WITH TIME ZONE
);

-- 2. Cameras Table
CREATE TABLE IF NOT EXISTS cameras (
    id VARCHAR(50) PRIMARY KEY,
    camera_id VARCHAR(50) UNIQUE NOT NULL,
    name VARCHAR(100) NOT NULL,
    latitude DOUBLE PRECISION NOT NULL,
    longitude DOUBLE PRECISION NOT NULL,
    location VARCHAR(255),
    road_name VARCHAR(255),
    direction VARCHAR(50),
    status camera_status DEFAULT 'OFFLINE',
    stream_type VARCHAR(50) DEFAULT 'DemoVideoSource',
    last_heartbeat TIMESTAMP WITH TIME ZONE,
    fps INTEGER,
    processing_latency_ms INTEGER,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    geom geometry(Point, 4326)
);

-- 3. Vehicles Table
CREATE TABLE IF NOT EXISTS vehicles (
    plate_number VARCHAR(50) PRIMARY KEY,
    first_seen TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    last_seen TIMESTAMP WITH TIME ZONE,
    predicted_type vehicle_type,
    predicted_color VARCHAR(50)
);

-- 4. Detections Table
CREATE TABLE IF NOT EXISTS detections (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    detection_id VARCHAR(100) UNIQUE,
    camera_id VARCHAR(50) REFERENCES cameras(id) ON DELETE CASCADE,
    timestamp TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    plate_number VARCHAR(50) REFERENCES vehicles(plate_number),
    raw_ocr_text VARCHAR(100),
    normalized_plate_number VARCHAR(50),
    detection_confidence DOUBLE PRECISION,
    ocr_confidence DOUBLE PRECISION,
    quality_score DOUBLE PRECISION,
    overall_confidence DOUBLE PRECISION,
    confidence_level confidence_level,
    vehicle_image_path VARCHAR(255),
    plate_crop_path VARCHAR(255),
    enhanced_crop_path VARCHAR(255),
    track_id VARCHAR(100),
    latitude DOUBLE PRECISION,
    longitude DOUBLE PRECISION,
    format_valid BOOLEAN,
    processing_mode VARCHAR(50),
    review_status VARCHAR(50) DEFAULT 'PENDING',
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    geom geometry(Point, 4326)
);

-- 5. Trajectory Points
CREATE TABLE IF NOT EXISTS trajectory_points (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    plate_number VARCHAR(50) REFERENCES vehicles(plate_number) ON DELETE CASCADE,
    camera_id VARCHAR(50) REFERENCES cameras(id) ON DELETE SET NULL,
    detection_id UUID REFERENCES detections(id),
    timestamp TIMESTAMP WITH TIME ZONE,
    sequence_order INTEGER NOT NULL,
    geom geometry(Point, 4326)
);

-- 6. Blacklist Table
CREATE TABLE IF NOT EXISTS blacklist (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    plate_number VARCHAR(50) UNIQUE NOT NULL,
    category VARCHAR(100),
    reason TEXT,
    status VARCHAR(50) DEFAULT 'ACTIVE',
    created_by UUID REFERENCES users(id) ON DELETE SET NULL,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    notes TEXT
);

-- 7. Alerts Table
CREATE TABLE IF NOT EXISTS alerts (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    type alert_type NOT NULL,
    severity VARCHAR(20) NOT NULL,
    title VARCHAR(255) NOT NULL,
    description TEXT,
    camera_id VARCHAR(50) REFERENCES cameras(id) ON DELETE SET NULL,
    plate_number VARCHAR(50),
    timestamp TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    is_resolved BOOLEAN DEFAULT FALSE,
    resolved_by UUID REFERENCES users(id) ON DELETE SET NULL,
    resolved_at TIMESTAMP WITH TIME ZONE,
    geom geometry(Point, 4326)
);

-- 8. Traffic Metrics
CREATE TABLE IF NOT EXISTS traffic_metrics (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    camera_id VARCHAR(50) REFERENCES cameras(id) ON DELETE CASCADE,
    time_bucket TIMESTAMP WITH TIME ZONE NOT NULL,
    vehicle_count INTEGER DEFAULT 0,
    car_count INTEGER DEFAULT 0,
    bike_count INTEGER DEFAULT 0,
    bus_count INTEGER DEFAULT 0,
    truck_count INTEGER DEFAULT 0,
    average_speed_kmh DOUBLE PRECISION,
    density_level VARCHAR(20)
);

-- 9. Origin-Destination Movements
CREATE TABLE IF NOT EXISTS od_movements (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    origin_camera_id VARCHAR(50) REFERENCES cameras(id) ON DELETE CASCADE,
    destination_camera_id VARCHAR(50) REFERENCES cameras(id) ON DELETE CASCADE,
    time_bucket TIMESTAMP WITH TIME ZONE NOT NULL,
    volume INTEGER DEFAULT 0,
    avg_travel_time_seconds DOUBLE PRECISION
);

-- 10. Audit Logs
CREATE TABLE IF NOT EXISTS audit_logs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES users(id) ON DELETE SET NULL,
    action VARCHAR(100) NOT NULL,
    resource VARCHAR(100),
    resource_id VARCHAR(255),
    timestamp TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    details TEXT,
    ip_address VARCHAR(50)
);

-- 11. System Settings
CREATE TABLE IF NOT EXISTS system_settings (
    key VARCHAR(100) PRIMARY KEY,
    value TEXT NOT NULL,
    description TEXT,
    updated_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 12. Processing Runs
CREATE TABLE IF NOT EXISTS processing_runs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    job_id VARCHAR(100) UNIQUE NOT NULL,
    source_type VARCHAR(50),
    source_name VARCHAR(255),
    start_time TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    end_time TIMESTAMP WITH TIME ZONE,
    total_frames INTEGER DEFAULT 0,
    total_detections INTEGER DEFAULT 0,
    accepted_count INTEGER DEFAULT 0,
    review_count INTEGER DEFAULT 0,
    failed_count INTEGER DEFAULT 0,
    processing_status VARCHAR(50) DEFAULT 'QUEUED',
    error_message TEXT
);

-- 13. Review Actions
CREATE TABLE IF NOT EXISTS review_actions (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    detection_id UUID NOT NULL REFERENCES detections(id) ON DELETE CASCADE,
    reviewer_action VARCHAR(50) NOT NULL,
    corrected_plate_number VARCHAR(50),
    comments TEXT,
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 14. Model Configurations
CREATE TABLE IF NOT EXISTS model_configurations (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    model_name VARCHAR(100) UNIQUE NOT NULL,
    model_version VARCHAR(50),
    confidence_threshold DOUBLE PRECISION DEFAULT 0.7,
    enabled BOOLEAN DEFAULT TRUE,
    configuration_json JSONB
);

INSERT INTO system_settings (key, value, description) VALUES
('retention_days', '30', 'Number of days to keep trajectory and detection data')
ON CONFLICT (key) DO NOTHING;

-- Indexes
CREATE INDEX IF NOT EXISTS idx_cameras_camera_id ON cameras(camera_id);
CREATE INDEX IF NOT EXISTS idx_detections_detection_id ON detections(detection_id);
CREATE INDEX IF NOT EXISTS idx_detections_camera_id ON detections(camera_id);
CREATE INDEX IF NOT EXISTS idx_detections_plate_number ON detections(plate_number);
CREATE INDEX IF NOT EXISTS idx_detections_timestamp ON detections(timestamp);
CREATE INDEX IF NOT EXISTS idx_trajectory_points_plate_number ON trajectory_points(plate_number);
CREATE INDEX IF NOT EXISTS idx_traffic_metrics_camera_time ON traffic_metrics(camera_id, time_bucket);
CREATE INDEX IF NOT EXISTS idx_alerts_timestamp ON alerts(timestamp);
CREATE INDEX IF NOT EXISTS idx_processing_runs_job_id ON processing_runs(job_id);
