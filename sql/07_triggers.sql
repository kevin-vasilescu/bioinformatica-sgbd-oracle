-- Part 10: triggers
-- 1) validation + length fill-in (BEFORE ROW)
CREATE OR REPLACE TRIGGER trg_seq_validate
BEFORE INSERT OR UPDATE OF nucleotides, seq_type ON sequences
FOR EACH ROW
BEGIN
  :NEW.nucleotides := UPPER(:NEW.nucleotides);
  :NEW.seq_length  := LENGTH(:NEW.nucleotides);
  IF :NEW.seq_type = 'DNA' AND NOT REGEXP_LIKE(:NEW.nucleotides, '^[ACGTN]+$') THEN
    RAISE_APPLICATION_ERROR(-20010, 'DNA sequence may only contain A,C,G,T,N');
  ELSIF :NEW.seq_type = 'RNA' AND NOT REGEXP_LIKE(:NEW.nucleotides, '^[ACGUN]+$') THEN
    RAISE_APPLICATION_ERROR(-20010, 'RNA sequence may only contain A,C,G,U,N');
  END IF;
END;
/

-- 2) audit (AFTER ROW)
CREATE OR REPLACE TRIGGER trg_seq_audit
AFTER INSERT OR UPDATE OR DELETE ON sequences
FOR EACH ROW
DECLARE
  v_action VARCHAR2(10);
BEGIN
  v_action := CASE WHEN INSERTING THEN 'INSERT' WHEN UPDATING THEN 'UPDATE' ELSE 'DELETE' END;
  INSERT INTO seq_log (log_id, seq_id, action, changed_by)
  VALUES (seq_log_id.NEXTVAL, NVL(:NEW.seq_id, :OLD.seq_id), v_action, USER);
END;
/

-- 3) mutation position must be inside the sequence (BEFORE ROW on mutations)
CREATE OR REPLACE TRIGGER trg_mut_check
BEFORE INSERT OR UPDATE ON mutations
FOR EACH ROW
DECLARE
  v_len sequences.seq_length%TYPE;
BEGIN
  SELECT seq_length INTO v_len FROM sequences WHERE seq_id = :NEW.seq_id;
  IF :NEW.position > v_len THEN
    RAISE_APPLICATION_ERROR(-20030, 'Mutation position exceeds sequence length (' || v_len || ')');
  END IF;
END;
/

-- 4) statement-level trigger: no deletes on weekends
CREATE OR REPLACE TRIGGER trg_seq_no_weekend
BEFORE DELETE ON sequences
BEGIN
  IF TO_CHAR(SYSDATE, 'DY', 'NLS_DATE_LANGUAGE=ENGLISH') IN ('SAT','SUN') THEN
    RAISE_APPLICATION_ERROR(-20040, 'Deleting sequences is not allowed on weekends');
  END IF;
END;
/

-- Tests
INSERT INTO sequences (seq_id, gene_id, seq_type, accession, nucleotides)
VALUES (seq_sequences_id.NEXTVAL, 1, 'DNA', 'NG_T1', 'atgcgc');              -- OK, uppercased, length 6
INSERT INTO sequences (seq_id, gene_id, seq_type, accession, nucleotides)
VALUES (seq_sequences_id.NEXTVAL, 1, 'DNA', 'NG_T2', 'AUGC');               -- error: U in DNA
INSERT INTO mutations VALUES (50, 1, 5000, 'A', 'G', 'SUBSTITUTION');       -- error: position too large
UPDATE sequences SET nucleotides = 'GGGCCC' WHERE accession = 'NG_T1';
DELETE FROM sequences WHERE accession = 'NG_T1';
SELECT * FROM seq_log ORDER BY log_id;
ROLLBACK;
