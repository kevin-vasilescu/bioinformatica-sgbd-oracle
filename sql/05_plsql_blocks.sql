-- Parts 3-7: anonymous blocks, control structures, composite types, cursors, exceptions
SET SERVEROUTPUT ON;

-- 3. Anonymous block + nested block + implicit cursor attributes
DECLARE
  v_total NUMBER;
BEGIN
  UPDATE sequences SET seq_length = LENGTH(nucleotides) WHERE seq_length IS NULL OR seq_length <> LENGTH(nucleotides);
  DBMS_OUTPUT.PUT_LINE('Rows updated: ' || SQL%ROWCOUNT);
  IF SQL%NOTFOUND THEN DBMS_OUTPUT.PUT_LINE('Nothing to update'); END IF;
  BEGIN  -- nested block
    DECLARE v_name organisms.scientific_name%TYPE;
    BEGIN
      SELECT scientific_name INTO v_name FROM organisms WHERE taxonomy_id = 9606;
      DBMS_OUTPUT.PUT_LINE('Organism: ' || v_name);
      SELECT COUNT(*) INTO v_total FROM sequences;
      DBMS_OUTPUT.PUT_LINE('Total sequences: ' || v_total || ', SQL%ROWCOUNT=' || SQL%ROWCOUNT);
    EXCEPTION WHEN NO_DATA_FOUND THEN DBMS_OUTPUT.PUT_LINE('Organism not found');
    END;
  END;
  DELETE FROM mutations WHERE mutation_id = -1;
  DBMS_OUTPUT.PUT_LINE('Deleted: ' || SQL%ROWCOUNT || ', FOUND=' || CASE WHEN SQL%FOUND THEN 'YES' ELSE 'NO' END);
  ROLLBACK;
END;
/

-- 4. IF, CASE, LOOP, WHILE, FOR and nested loops
DECLARE
  v_gc    NUMBER;
  v_class VARCHAR2(20);
  v_n     PLS_INTEGER;
BEGIN
  FOR s IN (SELECT accession, nucleotides FROM sequences ORDER BY seq_id) LOOP
    v_gc := gc_content(s.nucleotides);
    v_class := CASE
                 WHEN v_gc < 40 THEN 'Low GC'
                 WHEN v_gc BETWEEN 40 AND 60 THEN 'Medium GC'
                 ELSE 'High GC' END;
    DBMS_OUTPUT.PUT_LINE(RPAD(s.accession, 15) || RPAD(v_gc, 8) || v_class);
  END LOOP;

  -- nested loops: organisms -> genes -> sequence count
  FOR o IN (SELECT organism_id, scientific_name FROM organisms ORDER BY 1) LOOP
    DBMS_OUTPUT.PUT_LINE('== ' || o.scientific_name);
    FOR g IN (SELECT gene_id, symbol FROM genes WHERE organism_id = o.organism_id) LOOP
      SELECT COUNT(*) INTO v_n FROM sequences WHERE gene_id = g.gene_id;
      DBMS_OUTPUT.PUT_LINE('   ' || g.symbol || ': ' || v_n || ' sequences');
    END LOOP;
  END LOOP;

  -- WHILE: count nucleotides in the first sequence
  DECLARE
    v_seq VARCHAR2(4000);
    v_i   PLS_INTEGER := 1;
    v_a PLS_INTEGER := 0; v_c PLS_INTEGER := 0; v_g PLS_INTEGER := 0; v_t PLS_INTEGER := 0;
  BEGIN
    SELECT nucleotides INTO v_seq FROM sequences WHERE seq_id = 1;
    WHILE v_i <= LENGTH(v_seq) LOOP
      CASE SUBSTR(v_seq, v_i, 1)
        WHEN 'A' THEN v_a := v_a + 1;
        WHEN 'C' THEN v_c := v_c + 1;
        WHEN 'G' THEN v_g := v_g + 1;
        WHEN 'T' THEN v_t := v_t + 1;
        ELSE NULL;
      END CASE;
      v_i := v_i + 1;
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('A=' || v_a || ' C=' || v_c || ' G=' || v_g || ' T=' || v_t);
  END;
END;
/

-- 5. Composite types: RECORD, %ROWTYPE, collections
DECLARE
  TYPE t_stat IS RECORD (
    symbol  genes.symbol%TYPE,
    nr_seq  NUMBER,
    avg_gc  NUMBER
  );
  v_stat t_stat;
  v_gene genes%ROWTYPE;

  TYPE t_acc_list IS TABLE OF sequences.accession%TYPE;          -- nested table
  v_accs t_acc_list := t_acc_list();

  TYPE t_count IS TABLE OF PLS_INTEGER INDEX BY VARCHAR2(10);    -- associative array
  v_cnt t_count;

  TYPE t_codons IS VARRAY(3) OF VARCHAR2(3);
  v_codons t_codons := t_codons('AUG','UGG','UAA');
  v_key VARCHAR2(10);
BEGIN
  SELECT symbol, nr_sequences, avg_gc INTO v_stat FROM v_gene_summary WHERE symbol = 'INS';
  DBMS_OUTPUT.PUT_LINE(v_stat.symbol || ': ' || v_stat.nr_seq || ' sequences, average GC ' || v_stat.avg_gc);

  SELECT * INTO v_gene FROM genes WHERE symbol = 'TP53';
  DBMS_OUTPUT.PUT_LINE(v_gene.symbol || ' chromosome ' || v_gene.chromosome);

  SELECT accession BULK COLLECT INTO v_accs FROM sequences ORDER BY seq_id;
  DBMS_OUTPUT.PUT_LINE('Accessions: ' || v_accs.COUNT || ', first: ' || v_accs(v_accs.FIRST));

  FOR r IN (SELECT seq_type FROM sequences) LOOP
    IF v_cnt.EXISTS(r.seq_type) THEN v_cnt(r.seq_type) := v_cnt(r.seq_type) + 1;
    ELSE v_cnt(r.seq_type) := 1; END IF;
  END LOOP;
  v_key := v_cnt.FIRST;
  WHILE v_key IS NOT NULL LOOP
    DBMS_OUTPUT.PUT_LINE(v_key || ' -> ' || v_cnt(v_key));
    v_key := v_cnt.NEXT(v_key);
  END LOOP;

  FOR i IN 1 .. v_codons.COUNT LOOP
    DBMS_OUTPUT.PUT_LINE('Codon ' || v_codons(i) || ' -> ' || NVL(translate_rna(v_codons(i)), 'stop/unknown'));
  END LOOP;
END;
/

-- 6. Cursors: explicit, parameterized, FOR, REF CURSOR
DECLARE
  CURSOR c_genes IS SELECT gene_id, symbol FROM genes ORDER BY gene_id;
  v_id  genes.gene_id%TYPE;
  v_sym genes.symbol%TYPE;

  CURSOR c_mut (p_min_pos NUMBER, p_type VARCHAR2 DEFAULT 'SUBSTITUTION') IS
    SELECT symbol, position, change FROM v_mutation_details
    WHERE position >= p_min_pos AND mut_type = p_type ORDER BY position;

  v_ref SYS_REFCURSOR;
  v_acc sequences.accession%TYPE;
  v_len sequences.seq_length%TYPE;
BEGIN
  OPEN c_genes;
  LOOP
    FETCH c_genes INTO v_id, v_sym;
    EXIT WHEN c_genes%NOTFOUND;
    DBMS_OUTPUT.PUT_LINE(c_genes%ROWCOUNT || '. ' || v_sym);
  END LOOP;
  CLOSE c_genes;

  FOR m IN c_mut(20) LOOP
    DBMS_OUTPUT.PUT_LINE(m.symbol || ' pos ' || m.position || ' ' || m.change);
  END LOOP;

  OPEN v_ref FOR SELECT accession, seq_length FROM sequences WHERE seq_type = 'RNA';
  LOOP
    FETCH v_ref INTO v_acc, v_len;
    EXIT WHEN v_ref%NOTFOUND;
    DBMS_OUTPUT.PUT_LINE('RNA ' || v_acc || ' (' || v_len || ' nt)');
  END LOOP;
  CLOSE v_ref;
END;
/

-- 7. Exception handling
DECLARE
  e_no_mut EXCEPTION;
  e_child  EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_child, -2292);   -- ORA-02292 child record found
  v_sym genes.symbol%TYPE;
  v_n   NUMBER;
BEGIN
  BEGIN
    SELECT symbol INTO v_sym FROM genes WHERE symbol = 'XYZ';
  EXCEPTION WHEN NO_DATA_FOUND THEN DBMS_OUTPUT.PUT_LINE('NO_DATA_FOUND: gene XYZ does not exist');
  END;
  BEGIN
    SELECT symbol INTO v_sym FROM genes WHERE organism_id = 1;
  EXCEPTION WHEN TOO_MANY_ROWS THEN DBMS_OUTPUT.PUT_LINE('TOO_MANY_ROWS: multiple human genes');
  END;
  BEGIN
    DELETE FROM genes WHERE gene_id = 1;
  EXCEPTION WHEN e_child THEN DBMS_OUTPUT.PUT_LINE('Cannot delete gene: it has related sequences (ORA-02292)');
  END;
  BEGIN
    INSERT INTO mutations VALUES (99,1,5,'A','A','SUBSTITUTION');
  EXCEPTION WHEN OTHERS THEN DBMS_OUTPUT.PUT_LINE('Error ' || SQLCODE || ': ' || SQLERRM);
  END;
  SELECT COUNT(*) INTO v_n FROM mutations WHERE seq_id = 5;
  IF v_n = 0 THEN RAISE e_no_mut; END IF;
EXCEPTION
  WHEN e_no_mut THEN DBMS_OUTPUT.PUT_LINE('Custom exception: sequence 5 has no mutations');
END;
/
ROLLBACK;

-- Using the functions/procedures
SELECT accession, gc_content(nucleotides) gc, translate_rna(transcribe(nucleotides)) protein
FROM sequences WHERE seq_type = 'DNA' AND seq_id IN (1,2);
EXEC gene_report('INS');
EXEC find_motif(1, 'CC');
EXEC add_sequence(2, 'DNA', 'NG_TEST_001', 'ATGCATGC');
EXEC add_sequence(2, 'DNA', 'NG_TEST_002', 'ATGXXTGC');
EXEC add_sequence(999, 'DNA', 'NG_TEST_003', 'ATGC');
