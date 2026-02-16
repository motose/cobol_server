       IDENTIFICATION DIVISION.
       PROGRAM-ID. cobol_server.

       DATA DIVISION.
       WORKING-STORAGE SECTION.
       01 PORT                PIC 9(4) COMP-5 VALUE 8105.
       01 SQL-QUERY            PIC X(512).
       01 DB-RES               USAGE POINTER.
       01 DB-ROW               USAGE POINTER.
       01 COL-DATA-PTR         USAGE POINTER.
       01 STR-PTR              PIC 9(5) COMP-5.
       01 ADDR-PTR             PIC 9(3) COMP-5.  *> 住所結合用
       01 I                    PIC 9(2) COMP-5.
       01 FULL-ADDR            PIC X(150).
       01 DISPLAY-ZIP          PIC X(10).
       01 CLEAN-ZIP            PIC X(10).
       01 CLEAN-ADDR           PIC X(100).
       01 COBOL-LOGO           PIC X(64) VALUE
           "https://gnucobol.sourceforge.io/images/shire_200.png".

       LINKAGE SECTION.
       01 L-ZIP                PIC X(10).
       01 L-ADDR               PIC X(100).
       01 L-HTML               PIC X(65536).
       01 L-COL-STR            PIC X(100).

       PROCEDURE DIVISION.
           DISPLAY "Starting COBOL DB Service (cobol_server)..."
           CALL "start_cobol_db_server" USING BY VALUE PORT
           STOP RUN.

       ENTRY "generate_html_logic" USING L-ZIP, L-ADDR, L-HTML.
           MOVE LOW-VALUES TO L-HTML.
           MOVE 1 TO STR-PTR.

           MOVE SPACES TO CLEAN-ZIP CLEAN-ADDR.
           STRING L-ZIP  DELIMITED BY X"00" INTO CLEAN-ZIP.
           STRING L-ADDR DELIMITED BY X"00" INTO CLEAN-ADDR.

           *> 1. HTML ヘッダー
           STRING
               "<!DOCTYPE html><html><head><meta charset='utf-8'>"
               "<link rel='icon' href='" COBOL-LOGO "' type='image/png'>"
               "<title>COBOL DB サービス</title>"
               "<style>"
               "body { margin: 0; font-family: sans-serif; background-color: #1a1c1e; color: #e1e1e1; }"
               ".header { background-color: #ffffff; color: #1a1a1a; padding: 0 20px; display: flex; align-items: center; justify-content: space-between; height: 65px; box-shadow: 0 2px 10px rgba(0,0,0,0.3); }"
               ".container { padding: 40px; max-width: 1000px; margin: 0 auto; }"
               ".search-row { display: flex; gap: 20px; margin-bottom: 20px; }"
               ".card { background: #2d2f31; padding: 25px; border-radius: 12px; border: 1px solid #3e4042; flex: 1; }"
               "h2 { margin-top: 0; color: #00a8cc; font-size: 1.2rem; }"
               ".action-btn { padding: 8px 14px; border-radius: 6px; text-decoration: none; font-size: 12px; font-weight: bold; color: white; border: none; cursor: pointer; }"
               ".maps-btn { background-color: #d93025; } .ai-btn { background-color: #10a37f; }"
               "input[type='text'] { width: 100%; padding: 12px; background: #1a1c1e; border: 1px solid #4e5052; border-radius: 6px; color: white; box-sizing: border-box; }"
               "button.search-btn { width: 100%; padding: 12px; background-color: #00a8cc; color: white; border: none; border-radius: 6px; cursor: pointer; font-weight: bold; margin-top: 15px; }"
               "table { width: 100%; border-collapse: collapse; margin-top: 20px; background: #26282a; border-radius: 8px; overflow: hidden; }"
               "td { border-bottom: 1px solid #3e4042; padding: 15px 10px; }"
               ".nav-btn { display: inline-flex; align-items: center; padding: 6px 16px; margin-right: 12px; border-radius: 20px; text-decoration: none; font-size: 13px; font-weight: bold; color: #1a1a1a; border: 1px solid #ddd; }"
               "</style>"
               "<script>"
               "function openMap(a){window.open('https://www.google.com/maps/search/?api=1&query='+encodeURIComponent(a),'_blank');}"
               "function openAI(a){window.open('https://chatgpt.com/?q='+encodeURIComponent(a+'について詳しく教えて'),'_blank');}"
               "</script></head><body>"
               "<div class='header'><div style='display:flex; align-items:center;'>"
               "<img src='" COBOL-LOGO "' style='height:45px;margin-right:15px;'>"
               "<span style='font-size:1.6rem; font-weight:bold;'>COBOL DB <span style='color:#00a8cc;'>サービス</span></span></div>"
               "<div style='display:flex; align-items:center;'>"
               "<a href='https://ja.wikipedia.org/wiki/COBOL' target='_blank' class='nav-btn'>Info</a>"
               "<a href='/docs/readme.html' class='nav-btn'>ReadMe</a>"
               "<img src='https://sv1.etech21.net/assets/eTech21.png' style='height:35px;margin-left:10px;'>"
               "<span style='font-size:1.3rem; font-weight:bold; color:#444; margin-left:10px;'>e-Tech21.net</span></div></div>"
               "<div class='container'><div class='search-row'>"
               "<div class='card'><h2>住所から検索</h2><form action='/' method='GET'>"
               "<input type='text' name='addr' placeholder='例: 新宿区' value=''> "
               "<button type='submit' class='search-btn'>住所で検索</button></form></div>"
               "<div class='card'><h2>郵便番号から検索</h2><form action='/' method='GET'>"
               "<input type='text' name='zip' placeholder='例: 1600021' maxlength='7' value=''> "
               "<button type='submit' class='search-btn'>番号で検索</button></form></div>"
               "</div>"
               DELIMITED BY SIZE INTO L-HTML WITH POINTER STR-PTR.

           *> 2. SQLクエリ構築
           MOVE SPACES TO SQL-QUERY.
           IF CLEAN-ADDR NOT = SPACES
               STRING "SELECT zipcode, prefectures, city, town FROM zipcode WHERE CONCAT(prefectures, city, town) LIKE '%"
                      CLEAN-ADDR DELIMITED BY "  " "%' LIMIT 50" INTO SQL-QUERY
           ELSE IF CLEAN-ZIP NOT = SPACES
               STRING "SELECT zipcode, prefectures, city, town FROM zipcode WHERE zipcode LIKE '"
                      CLEAN-ZIP DELIMITED BY "  " "%' LIMIT 50" INTO SQL-QUERY
           END-IF.

           IF SQL-QUERY NOT = SPACES
               INSPECT SQL-QUERY REPLACING TRAILING SPACE BY X"00"
               CALL "db_execute_query" USING BY REFERENCE SQL-QUERY RETURNING DB-RES

               IF DB-RES NOT = NULL
                   STRING "<div class='card'><h2>検索結果</h2><table>" DELIMITED BY SIZE INTO L-HTML WITH POINTER STR-PTR
                   PERFORM UNTIL 0 = 1
                       CALL "mysql_fetch_row" USING BY VALUE DB-RES RETURNING DB-ROW
                       IF DB-ROW = NULL EXIT PERFORM END-IF

                       *> 郵便番号の処理
                       CALL "get_col_ptr" USING BY VALUE DB-ROW BY VALUE 0 RETURNING COL-DATA-PTR
                       SET ADDRESS OF L-COL-STR TO COL-DATA-PTR
                       MOVE SPACES TO DISPLAY-ZIP
                       STRING L-COL-STR(1:3) "-" L-COL-STR(4:4) INTO DISPLAY-ZIP

                       *> 住所連結 (ADDR-PTRを使用して修正)
                       MOVE SPACES TO FULL-ADDR
                       MOVE 1 TO ADDR-PTR
                       PERFORM VARYING I FROM 1 BY 1 UNTIL I > 3
                           CALL "get_col_ptr" USING BY VALUE DB-ROW BY VALUE I RETURNING COL-DATA-PTR
                           SET ADDRESS OF L-COL-STR TO COL-DATA-PTR
                           STRING L-COL-STR DELIMITED BY X"00" " " 
                                  INTO FULL-ADDR WITH POINTER ADDR-PTR
                       END-PERFORM

                       STRING "<tr><td><b style='color:#00a8cc;'>〒" DISPLAY-ZIP "</b></td>"
                              "<td>" FULL-ADDR DELIMITED BY "  " "</td>"
                              "<td><div style='display:flex;gap:8px;'>"
                              "<button onclick=""openMap('" FULL-ADDR DELIMITED BY "  " "')"" class='action-btn maps-btn'>MAP</button>"
                              "<button onclick=""openAI('" FULL-ADDR DELIMITED BY "  " "')"" class='action-btn ai-btn'>AI</button>"
                              "</div></td></tr>" DELIMITED BY SIZE INTO L-HTML WITH POINTER STR-PTR
                   END-PERFORM
                   STRING "</table></div>" DELIMITED BY SIZE INTO L-HTML WITH POINTER STR-PTR
                   CALL "mysql_free_result" USING BY VALUE DB-RES
               END-IF
           END-IF

           STRING "</div></body></html>" DELIMITED BY SIZE INTO L-HTML WITH POINTER STR-PTR
           GOBACK.
