-- Part 8: functions and procedures
SET SERVEROUTPUT ON;

CREATE OR REPLACE FUNCTION gc_content (p_seq IN VARCHAR2) RETURN NUMBER IS
  v_gc  NUMBER := 0;
  v_tot NUMBER := 0;
  v_c   CHAR(1);
BEGIN
  IF p_seq IS NULL OR LENGTH(p_seq) = 0 THEN
    RETURN NULL;
  END IF;
  FOR i IN 1 .. LENGTH(p_seq) LOOP
    v_c := UPPER(SUBSTR(p_seq, i, 1));
    IF v_c IN ('A','C','G','T','U') THEN
      v_tot := v_tot + 1;
      IF v_c IN ('G','C') THEN v_gc := v_gc + 1; END IF;
    END IF;
  END LOOP;
  IF v_tot = 0 THEN RETURN NULL; END IF;
  RETURN ROUND(v_gc * 100 / v_tot, 2);
END gc_content;
/

CREATE OR REPLACE FUNCTION transcribe (p_dna IN VARCHAR2) RETURN VARCHAR2 IS
BEGIN
  -- coding strand: DNA -> mRNA (T becomes U)
  RETURN REPLACE(UPPER(p_dna), 'T', 'U');
END transcribe;
/

CREATE OR REPLACE FUNCTION reverse_complement (p_dna IN VARCHAR2) RETURN VARCHAR2 IS
  v_res VARCHAR2(4000) := '';
  v_c   CHAR(1);
BEGIN
  FOR i IN REVERSE 1 .. LENGTH(p_dna) LOOP
    v_c := UPPER(SUBSTR(p_dna, i, 1));
    v_res := v_res || CASE v_c
                        WHEN 'A' THEN 'T'
                        WHEN 'T' THEN 'A'
                        WHEN 'C' THEN 'G'
                        WHEN 'G' THEN 'C'
                        ELSE 'N' END;
  END LOOP;
  RETURN v_res;
END reverse_complement;
/

CREATE OR REPLACE FUNCTION translate_rna (p_rna IN VARCHAR2) RETURN VARCHAR2 IS
  -- genetic code table, base order U,C,A,G
  c_bases CONSTANT VARCHAR2(4)  := 'UCAG';
  c_aa    CONSTANT VARCHAR2(64) := 'FFLLSSSSYY**CC*WLLLLPPPPHHQQRRRRIIIMTTTTNNKKSSRRVVVVAAAADDEEGGGG';
  v_prot  VARCHAR2(2000) := '';
  v_i1 PLS_INTEGER; v_i2 PLS_INTEGER; v_i3 PLS_INTEGER;
  v_aa CHAR(1);
  v_start PLS_INTEGER;
BEGIN
  v_start := INSTR(UPPER(p_rna), 'AUG');
  IF v_start = 0 THEN
    RETURN NULL;   -- no start codon found
  END IF;
  FOR i IN 0 .. TRUNC((LENGTH(p_rna) - v_start + 1) / 3) - 1 LOOP
    v_i1 := INSTR(c_bases, SUBSTR(UPPER(p_rna), v_start + i*3,     1)) - 1;
    v_i2 := INSTR(c_bases, SUBSTR(UPPER(p_rna), v_start + i*3 + 1, 1)) - 1;
    v_i3 := INSTR(c_bases, SUBSTR(UPPER(p_rna), v_start + i*3 + 2, 1)) - 1;
    EXIT WHEN v_i1 < 0 OR v_i2 < 0 OR v_i3 < 0;
    v_aa := SUBSTR(c_aa, v_i1*16 + v_i2*4 + v_i3 + 1, 1);
    EXIT WHEN v_aa = '*';          -- stop codon
    v_prot := v_prot || v_aa;
  END LOOP;
  RETURN v_prot;
END translate_rna;
/

CREATE OR REPLACE PROCEDURE add_sequence (
  p_gene_id   IN genes.gene_id%TYPE,
  p_type      IN sequences.seq_type%TYPE,
  p_accession IN sequences.accession%TYPE,
  p_nuc       IN VARCHAR2
) IS
  v_cnt NUMBER;
  e_invalid_seq EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_invalid_seq, -20010);
BEGIN
  SELECT COUNT(*) INTO v_cnt FROM genes WHERE gene_id = p_gene_id;
  IF v_cnt = 0 THEN
    RAISE_APPLICATION_ERROR(-20011, 'Gene ' || p_gene_id || ' does not exist.');
  END IF;
  INSERT INTO sequences (seq_id, gene_id, seq_type, accession, nucleotides)
  VALUES (seq_sequences_id.NEXTVAL, p_gene_id, p_type, p_accession, UPPER(p_nuc));
  DBMS_OUTPUT.PUT_LINE('Sequence ' || p_accession || ' added.');
EXCEPTION
  WHEN DUP_VAL_ON_INDEX THEN
    DBMS_OUTPUT.PUT_LINE('Error: accession ' || p_accession || ' already exists.');
  WHEN e_invalid_seq THEN
    DBMS_OUTPUT.PUT_LINE('Error: sequence contains invalid characters.');
END add_sequence;
/

CREATE OR REPLACE PROCEDURE find_motif (
  p_seq_id IN sequences.seq_id%TYPE,
  p_motif  IN VARCHAR2
) IS
  v_seq   sequences.nucleotides%TYPE;
  v_pos   PLS_INTEGER := 0;
  v_count PLS_INTEGER := 0;
BEGIN
  SELECT nucleotides INTO v_seq FROM sequences WHERE seq_id = p_seq_id;
  LOOP
    v_pos := INSTR(v_seq, UPPER(p_motif), v_pos + 1);
    EXIT WHEN v_pos = 0;
    v_count := v_count + 1;
    DBMS_OUTPUT.PUT_LINE('Motif ' || p_motif || ' found at position ' || v_pos);
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Total occurrences: ' || v_count);
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    DBMS_OUTPUT.PUT_LINE('Sequence ' || p_seq_id || ' does not exist.');
END find_motif;
/

CREATE OR REPLACE PROCEDURE gene_report (p_symbol IN genes.symbol%TYPE) IS
  CURSOR c_seq (cp_gene NUMBER) IS
    SELECT accession, seq_type, seq_length, nucleotides
    FROM sequences WHERE gene_id = cp_gene ORDER BY seq_id;
  v_gene genes%ROWTYPE;
  v_org  organisms.scientific_name%TYPE;
BEGIN
  SELECT * INTO v_gene FROM genes WHERE UPPER(symbol) = UPPER(p_symbol);
  SELECT scientific_name INTO v_org FROM organisms WHERE organism_id = v_gene.organism_id;
  DBMS_OUTPUT.PUT_LINE('Gene: ' || v_gene.symbol || ' (' || v_gene.gene_name || ') - ' || v_org);
  FOR r IN c_seq(v_gene.gene_id) LOOP
    DBMS_OUTPUT.PUT_LINE('  ' || r.seq_type || ' ' || r.accession || ' length=' || r.seq_length ||
                         ' GC%=' || gc_content(r.nucleotides));
  END LOOP;
EXCEPTION
  WHEN NO_DATA_FOUND THEN DBMS_OUTPUT.PUT_LINE('Gene ' || p_symbol || ' does not exist.');
  WHEN TOO_MANY_ROWS THEN DBMS_OUTPUT.PUT_LINE('Ambiguous symbol: ' || p_symbol);
END gene_report;
/
