      ******************************************************************
      * CCSTMT - Credit Card Statement Generator
      * 
      * Reads a transaction file and an account master file,
      * calculates interest on carried balance, and produces
      * a formatted monthly statement.
      *
      * Demonstrates correct handling of:
      *   - COMPUTE ROUNDED for financial precision
      *   - FILE STATUS for proper I/O error handling
      *   - Control break logic for account grouping
      *   - Signed arithmetic with payments (negative amounts)
      *   - Over-limit detection
      ******************************************************************
       IDENTIFICATION DIVISION.
       PROGRAM-ID. CCSTMT.

       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT ACCT-FILE   ASSIGN TO 'ccstmt-acct.dat'
                  ORGANIZATION IS LINE SEQUENTIAL
                  FILE STATUS IS WS-ACCT-STATUS.

           SELECT TRAN-FILE   ASSIGN TO 'ccstmt-tran.dat'
                  ORGANIZATION IS LINE SEQUENTIAL
                  FILE STATUS IS WS-TRAN-STATUS.

           SELECT STMT-FILE   ASSIGN TO 'ccstmt-stmt.rpt'
                  ORGANIZATION IS LINE SEQUENTIAL
                  FILE STATUS IS WS-STMT-STATUS.

       DATA DIVISION.
       FILE SECTION.

       FD  ACCT-FILE.
       01  ACCT-REC.
           05  ACCT-NUM            PIC X(16).
           05  ACCT-NAME           PIC X(30).
           05  ACCT-LIMIT          PIC 9(7)V99.
           05  ACCT-PREV-BAL       PIC 9(7)V99.
           05  ACCT-APR            PIC 9(2)V99.

       FD  TRAN-FILE.
       01  TRAN-REC.
           05  TRAN-ACCT           PIC X(16).
           05  TRAN-DATE           PIC X(10).
           05  TRAN-DESC           PIC X(30).
           05  TRAN-AMT            PIC 9(5)V99.
           05  TRAN-TYPE           PIC X(1).
               88  TRAN-IS-PURCHASE    VALUE 'P'.
               88  TRAN-IS-PAYMENT     VALUE 'C'.

       FD  STMT-FILE.
       01  STMT-LINE               PIC X(80).

       WORKING-STORAGE SECTION.

       01  WS-FILE-STATUS.
           05  WS-ACCT-STATUS      PIC XX.
           05  WS-TRAN-STATUS      PIC XX.
           05  WS-STMT-STATUS      PIC XX.

       01  WS-FLAGS.
           05  WS-ACCT-EOF         PIC X(1) VALUE 'N'.
               88  ACCT-EOF                 VALUE 'Y'.
           05  WS-TRAN-EOF         PIC X(1) VALUE 'N'.
               88  TRAN-EOF                 VALUE 'Y'.

       01  WS-ACCUMULATORS.
           05  WS-PURCHASES        PIC S9(7)V99 VALUE ZERO.
           05  WS-PAYMENTS         PIC S9(7)V99 VALUE ZERO.
           05  WS-INTEREST         PIC S9(7)V99 VALUE ZERO.
           05  WS-NEW-BALANCE      PIC S9(7)V99 VALUE ZERO.
           05  WS-MONTHLY-RATE     PIC S9V9(6)  VALUE ZERO.
           05  WS-TRAN-COUNT       PIC 9(4) VALUE ZERO.

       01  WS-CURRENT-ACCT         PIC X(16) VALUE SPACES.

       01  WS-STMT-HEADER-1        PIC X(80) VALUE ALL '='.

       01  WS-STMT-HEADER-2.
           05  FILLER              PIC X(04) VALUE '  > '.
           05  WS-HDR-NAME         PIC X(30).
           05  FILLER              PIC X(46) VALUE SPACES.

       01  WS-STMT-HEADER-3.
           05  FILLER              PIC X(13) VALUE '  Account:  '.
           05  WS-HDR-ACCT         PIC X(16).
           05  FILLER              PIC X(15) VALUE '  Credit Lim: '.
           05  WS-HDR-LIMIT        PIC $,$$$,$$9.99.
           05  FILLER              PIC X(24) VALUE SPACES.

       01  WS-STMT-HEADER-4.
           05  FILLER              PIC X(13) VALUE '  APR:       '.
           05  WS-HDR-APR          PIC Z9.99.
           05  FILLER              PIC X(01) VALUE '%'.
           05  FILLER              PIC X(09) VALUE '  Prev: '.
           05  WS-HDR-PREV-BAL     PIC $,$$$,$$9.99.
           05  FILLER              PIC X(28) VALUE SPACES.

       01  WS-STMT-COL-HDR.
           05  FILLER              PIC X(14) VALUE '  Date      '.
           05  FILLER              PIC X(32)
               VALUE 'Description                     '.
           05  FILLER              PIC X(14) VALUE '        Amount'.
           05  FILLER              PIC X(20) VALUE SPACES.

       01  WS-STMT-DETAIL.
           05  FILLER              PIC X(02) VALUE SPACES.
           05  WS-DTL-DATE         PIC X(10).
           05  FILLER              PIC X(02) VALUE SPACES.
           05  WS-DTL-DESC         PIC X(30).
           05  FILLER              PIC X(01) VALUE SPACES.
           05  WS-DTL-SIGN         PIC X(01).
           05  WS-DTL-AMT          PIC $$,$$$,$$9.99.
           05  FILLER              PIC X(21) VALUE SPACES.

       01  WS-STMT-SEPARATOR.
           05  FILLER              PIC X(46) VALUE SPACES.
           05  FILLER              PIC X(14) VALUE '--------------'.
           05  FILLER              PIC X(20) VALUE SPACES.

       01  WS-STMT-SUMMARY-1.
           05  FILLER              PIC X(34)
               VALUE '  Purchases:                      '.
           05  WS-SUM-PURCHASES    PIC $$,$$$,$$9.99.
           05  FILLER              PIC X(33) VALUE SPACES.

       01  WS-STMT-SUMMARY-2.
           05  FILLER              PIC X(33)
               VALUE '  Payments:                      '.
           05  WS-SUM-PAY-SIGN     PIC X(01).
           05  WS-SUM-PAYMENTS     PIC $$,$$$,$$9.99.
           05  FILLER              PIC X(33) VALUE SPACES.

       01  WS-STMT-SUMMARY-3.
           05  FILLER              PIC X(34)
               VALUE '  Interest Charged:               '.
           05  WS-SUM-INTEREST     PIC $$,$$$,$$9.99.
           05  FILLER              PIC X(33) VALUE SPACES.

       01  WS-STMT-SUMMARY-4.
           05  FILLER              PIC X(33)
               VALUE '  >>> NEW BALANCE:               '.
           05  WS-SUM-BAL-SIGN     PIC X(01).
           05  WS-SUM-NEW-BAL      PIC $$,$$$,$$9.99.
           05  FILLER              PIC X(33) VALUE SPACES.

       01  WS-STMT-OVERLIMIT.
           05  FILLER              PIC X(04) VALUE SPACES.
           05  FILLER              PIC X(40)
               VALUE '*** ACCOUNT IS OVER CREDIT LIMIT ***'.
           05  FILLER              PIC X(36) VALUE SPACES.

       PROCEDURE DIVISION.

       0000-MAIN.
           PERFORM 1000-OPEN-FILES
           PERFORM 2000-READ-ACCT
           PERFORM 2100-READ-TRAN

           PERFORM UNTIL ACCT-EOF
               PERFORM 3000-PROCESS-ACCOUNT
           END-PERFORM

           PERFORM 9000-CLOSE-FILES
           DISPLAY 'CCSTMT: Statement generated successfully.'
           STOP RUN
           .

       1000-OPEN-FILES.
           OPEN INPUT  ACCT-FILE
           IF WS-ACCT-STATUS NOT = '00'
               DISPLAY 'ERROR OPENING ACCOUNT FILE: ' WS-ACCT-STATUS
               STOP RUN
           END-IF

           OPEN INPUT  TRAN-FILE
           IF WS-TRAN-STATUS NOT = '00'
               DISPLAY 'ERROR OPENING TRANSACTION FILE: '
                   WS-TRAN-STATUS
               STOP RUN
           END-IF

           OPEN OUTPUT STMT-FILE
           IF WS-STMT-STATUS NOT = '00'
               DISPLAY 'ERROR OPENING STATEMENT FILE: '
                   WS-STMT-STATUS
               STOP RUN
           END-IF
           .

       2000-READ-ACCT.
           READ ACCT-FILE
               AT END SET ACCT-EOF TO TRUE
           END-READ
           IF WS-ACCT-STATUS NOT = '00'
               AND WS-ACCT-STATUS NOT = '10'
               DISPLAY 'READ ERROR ACCOUNT FILE: ' WS-ACCT-STATUS
               STOP RUN
           END-IF
           .

       2100-READ-TRAN.
           READ TRAN-FILE
               AT END SET TRAN-EOF TO TRUE
           END-READ
           IF WS-TRAN-STATUS NOT = '00'
               AND WS-TRAN-STATUS NOT = '10'
               DISPLAY 'READ ERROR TRAN FILE: ' WS-TRAN-STATUS
               STOP RUN
           END-IF
           .

       3000-PROCESS-ACCOUNT.
           MOVE ACCT-NUM TO WS-CURRENT-ACCT
           MOVE ZERO TO WS-PURCHASES
           MOVE ZERO TO WS-PAYMENTS
           MOVE ZERO TO WS-INTEREST
           MOVE ZERO TO WS-NEW-BALANCE
           MOVE ZERO TO WS-TRAN-COUNT

           PERFORM 3100-CALC-INTEREST
           PERFORM 3200-WRITE-HEADER

           PERFORM UNTIL TRAN-EOF
                      OR TRAN-ACCT NOT = WS-CURRENT-ACCT
               PERFORM 3400-PROCESS-TRAN
           END-PERFORM

           PERFORM 3500-WRITE-SUMMARY
           PERFORM 2000-READ-ACCT
           .

       3100-CALC-INTEREST.
      *    Monthly rate = APR / 12 / 100
      *    Interest charged only on positive carried balance
           IF ACCT-PREV-BAL > ZERO
               COMPUTE WS-MONTHLY-RATE ROUNDED
                   = ACCT-APR / 1200
               END-COMPUTE
               COMPUTE WS-INTEREST ROUNDED
                   = ACCT-PREV-BAL * WS-MONTHLY-RATE
               END-COMPUTE
           ELSE
               MOVE ZERO TO WS-INTEREST
           END-IF
           .

       3200-WRITE-HEADER.
           WRITE STMT-LINE FROM WS-STMT-HEADER-1
           MOVE ACCT-NAME     TO WS-HDR-NAME
           WRITE STMT-LINE FROM WS-STMT-HEADER-2
           MOVE ACCT-NUM      TO WS-HDR-ACCT
           MOVE ACCT-LIMIT    TO WS-HDR-LIMIT
           WRITE STMT-LINE FROM WS-STMT-HEADER-3
           MOVE ACCT-APR      TO WS-HDR-APR
           MOVE ACCT-PREV-BAL TO WS-HDR-PREV-BAL
           WRITE STMT-LINE FROM WS-STMT-HEADER-4
           MOVE SPACES TO STMT-LINE
           WRITE STMT-LINE
           WRITE STMT-LINE FROM WS-STMT-COL-HDR
           WRITE STMT-LINE FROM WS-STMT-SEPARATOR
           .

       3400-PROCESS-TRAN.
           ADD 1 TO WS-TRAN-COUNT

           IF TRAN-IS-PURCHASE
               ADD TRAN-AMT TO WS-PURCHASES
           END-IF

           IF TRAN-IS-PAYMENT
               SUBTRACT TRAN-AMT FROM WS-PAYMENTS
           END-IF

           MOVE TRAN-DATE TO WS-DTL-DATE
           MOVE TRAN-DESC TO WS-DTL-DESC
           MOVE TRAN-AMT  TO WS-DTL-AMT

           IF TRAN-IS-PAYMENT
               MOVE '-' TO WS-DTL-SIGN
           ELSE
               MOVE ' ' TO WS-DTL-SIGN
           END-IF

           WRITE STMT-LINE FROM WS-STMT-DETAIL
           PERFORM 2100-READ-TRAN
           .

       3500-WRITE-SUMMARY.
      *    New balance = previous + interest + purchases + payments
      *    payments is negative, so addition is correct
           COMPUTE WS-NEW-BALANCE ROUNDED
               = ACCT-PREV-BAL
               + WS-INTEREST
               + WS-PURCHASES
               + WS-PAYMENTS
           END-COMPUTE

           WRITE STMT-LINE FROM WS-STMT-SEPARATOR

           MOVE WS-PURCHASES TO WS-SUM-PURCHASES
           WRITE STMT-LINE FROM WS-STMT-SUMMARY-1

           IF WS-PAYMENTS < ZERO
               MOVE '-' TO WS-SUM-PAY-SIGN
               COMPUTE WS-SUM-PAYMENTS = WS-PAYMENTS * -1
           ELSE
               MOVE ' ' TO WS-SUM-PAY-SIGN
               MOVE WS-PAYMENTS TO WS-SUM-PAYMENTS
           END-IF
           WRITE STMT-LINE FROM WS-STMT-SUMMARY-2

           MOVE WS-INTEREST TO WS-SUM-INTEREST
           WRITE STMT-LINE FROM WS-STMT-SUMMARY-3

           IF WS-NEW-BALANCE < ZERO
               MOVE '-' TO WS-SUM-BAL-SIGN
               COMPUTE WS-SUM-NEW-BAL = WS-NEW-BALANCE * -1
           ELSE
               MOVE ' ' TO WS-SUM-BAL-SIGN
               MOVE WS-NEW-BALANCE TO WS-SUM-NEW-BAL
           END-IF
           WRITE STMT-LINE FROM WS-STMT-SUMMARY-4

           IF WS-NEW-BALANCE > ACCT-LIMIT
               WRITE STMT-LINE FROM WS-STMT-OVERLIMIT
           END-IF

           MOVE SPACES TO STMT-LINE
           WRITE STMT-LINE
           WRITE STMT-LINE FROM WS-STMT-HEADER-1
           MOVE SPACES TO STMT-LINE
           WRITE STMT-LINE
           .

       9000-CLOSE-FILES.
           CLOSE ACCT-FILE
           CLOSE TRAN-FILE
           CLOSE STMT-FILE
           .
