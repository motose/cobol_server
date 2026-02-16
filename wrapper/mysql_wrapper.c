#include <microhttpd.h>
#include <mysql/mysql.h>
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
#include <unistd.h>  // sleep用
#include <signal.h>  // シグナル処理用

extern void cob_init(int argc, char **argv);
extern int  cob_tidy(void);
extern void generate_html_logic(const char* zip, const char* addr, char* html);

static MYSQL *g_conn = NULL;
static int keep_running = 1;

// systemctl stop 等の終了信号を受けた時の処理
void handle_signal(int sig) {
    keep_running = 0;
}

void db_connect() {
    g_conn = mysql_init(NULL);
    if (!mysql_real_connect(g_conn, "127.0.0.1", "cocozip", "BB4-QerHVORyNIzr", "zipcode_db", 0, NULL, 0)) {
        fprintf(stderr, "DB Connection Error: %s\n", mysql_error(g_conn));
    }
}

MYSQL_RES* db_execute_query(char* sql) {
    if (!g_conn) return NULL;
    if (mysql_query(g_conn, sql)) {
        fprintf(stderr, "MySQL Query Error: %s\n", mysql_error(g_conn));
        return NULL;
    }
    return mysql_store_result(g_conn);
}

char* get_col_ptr(MYSQL_ROW row, int idx) {
    if (row == NULL || row[idx] == NULL) return "";
    return row[idx];
}

enum MHD_Result handler(void *cls, struct MHD_Connection *connection,
                         const char *url, const char *method,
                         const char *version, const char *upload_data,
                         size_t *upload_data_size, void **con_cls) {
    if (*con_cls == NULL) { *con_cls = (void*)1; return MHD_YES; }

    const char *zip_val = MHD_lookup_connection_value(connection, MHD_GET_ARGUMENT_KIND, "zip");
    const char *addr_val = MHD_lookup_connection_value(connection, MHD_GET_ARGUMENT_KIND, "addr");

    char clean_zip[11];
    memset(clean_zip, ' ', 10); clean_zip[10] = '\0';
    if (zip_val) strncpy(clean_zip, zip_val, (strlen(zip_val) > 10 ? 10 : strlen(zip_val)));

    char clean_addr[101];
    memset(clean_addr, ' ', 100); clean_addr[100] = '\0';
    if (addr_val) strncpy(clean_addr, addr_val, (strlen(addr_val) > 100 ? 100 : strlen(addr_val)));

    static char html_buffer[65536];
    memset(html_buffer, 0, sizeof(html_buffer));

    generate_html_logic(clean_zip, clean_addr, html_buffer);

    struct MHD_Response *res = MHD_create_response_from_buffer(strlen(html_buffer), html_buffer, MHD_RESPMEM_MUST_COPY);
    MHD_add_response_header(res, "Content-Type", "text/html; charset=utf-8");
    enum MHD_Result ret = MHD_queue_response(connection, MHD_HTTP_OK, res);
    MHD_destroy_response(res);
    return ret;
}

void start_cobol_db_server(int port) {
    signal(SIGTERM, handle_signal);
    signal(SIGINT, handle_signal);

    cob_init(0, NULL);
    db_connect();
    
    struct MHD_Daemon *d = MHD_start_daemon(MHD_USE_SELECT_INTERNALLY, port, NULL, NULL, &handler, NULL, MHD_OPTION_END);
    
    if (d) {
        printf("COBOL DB サービス 稼働中 (forth_server) Port: %d\n", port);
        // systemctl対応: getcharではなくループで待機
        while (keep_running) {
            sleep(1); 
        }
        MHD_stop_daemon(d);
        if (g_conn) mysql_close(g_conn);
    }
    cob_tidy();
}
