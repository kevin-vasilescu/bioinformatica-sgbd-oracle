-- Part 9: package
CREATE OR REPLACE PACKAGE bio_pkg IS
  TYPE t_base_count IS RECORD (a PLS_INTEGER, c PLS_INTEGER, g PLS_INTEGER, t_u PLS_INTEGER);

  FUNCTION  base_count (p_seq IN VARCHAR2) RETURN t_base_count;
  FUNCTION  gene_gc (p_gene_id IN NUMBER) RETURN NUMBER;
  FUNCTION  is_palindromic (p_dna IN VARCHAR2) RETURN BOOLEAN;
  PROCEDURE add_mutation (p_seq_id NUMBER, p_pos NUMBER, p_alt CHAR);
  PROCEDURE print_stats;
END bio_pkg;
/

CREATE OR REPLACE PACKAGE BODY bio_pkg IS
  g_calls PLS_INTEGER := 0;   -- package variable

  FUNCTION base_count (p_seq IN VARCHAR2) RETURN t_base_count IS
    r t_base_count;
  BEGIN
    r.a := 0; r.c := 0; r.g := 0; r.t_u := 0;
    FOR i IN 1 .. LENGTH(p_seq) LOOP
      CASE UPPER(SUBSTR(p_seq, i, 1))
        WHEN 'A' THEN r.a := r.a + 1;
        WHEN 'C' THEN r.c := r.c + 1;
        WHEN 'G' THEN r.g := r.g + 1;
        WHEN 'T' THEN r.t_u := r.t_u + 1;
        WHEN 'U' THEN r.t_u := r.t_u + 1;
        ELSE NULL;
      END CASE;
    END LOOP;
    RETURN r;
  END base_count;

  FUNCTION gene_gc (p_gene_id IN NUMBER) RETURN NUMBER IS
    v_gc NUMBER;
  BEGIN
    g_calls := g_calls + 1;
    SELECT AVG(gc_content(nucleotides)) INTO v_gc FROM sequences WHERE gene_id = p_gene_id;
    RETURN ROUND(v_gc, 2);
  END gene_gc;

  FUNCTION is_palindromic (p_dna IN VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    RETURN UPPER(p_dna) = reverse_complement(p_dna);   -- restriction-site palindrome (e.g. GAATTC)
  END is_palindromic;

  PROCEDURE add_mutation (p_seq_id NUMBER, p_pos NUMBER, p_alt CHAR) IS
    v_nuc sequences.nucleotides%TYPE;
    v_ref CHAR(1);
  BEGIN
    SELECT nucleotides INTO v_nuc FROM sequences WHERE seq_id = p_seq_id;
    IF p_pos > LENGTH(v_nuc) THEN
      RAISE_APPLICATION_ERROR(-20020, 'Position outside the sequence');
    END IF;
    v_ref := SUBSTR(v_nuc, p_pos, 1);
    INSERT INTO mutations VALUES ((SELECT NVL(MAX(mutation_id),0)+1 FROM mutations),
                                  p_seq_id, p_pos, v_ref, UPPER(p_alt), 'SUBSTITUTION');
    DBMS_OUTPUT.PUT_LINE('Mutation ' || v_ref || '>' || UPPER(p_alt) || ' at pos ' || p_pos);
  EXCEPTION
    WHEN NO_DATA_FOUND THEN DBMS_OUTPUT.PUT_LINE('Sequence not found');
  END add_mutation;

  PROCEDURE print_stats IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE('gene_gc calls in session: ' || g_calls);
  END print_stats;
END bio_pkg;
/

SET SERVEROUTPUT ON;
DECLARE
  r bio_pkg.t_base_count;
BEGIN
  r := bio_pkg.base_count('ATGCGCAATT');
  DBMS_OUTPUT.PUT_LINE('A='||r.a||' C='||r.c||' G='||r.g||' T/U='||r.t_u);
  DBMS_OUTPUT.PUT_LINE('GC TP53: ' || bio_pkg.gene_gc(1));
  IF bio_pkg.is_palindromic('GAATTC') THEN DBMS_OUTPUT.PUT_LINE('GAATTC is palindromic (EcoRI)'); END IF;
  bio_pkg.add_mutation(1, 40, 'A');
  bio_pkg.print_stats;
  ROLLBACK;
END;
/
