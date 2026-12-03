CREATE TABLE platform_job_review_comments (
 id VARCHAR(36) NOT NULL PRIMARY KEY,
 job_id VARCHAR(36) NOT NULL,
 submission_revision INT NOT NULL,
 item_code VARCHAR(60) NOT NULL,
 comment_text TEXT NOT NULL,
 reviewer_id VARCHAR(36) NOT NULL,
 created_at DATETIME(6) NOT NULL,
 CONSTRAINT fk_review_comment_job FOREIGN KEY(job_id) REFERENCES platform_jobs(id),
 CONSTRAINT uq_review_comment_revision_item UNIQUE(job_id,submission_revision,item_code)
);
