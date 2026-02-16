COBC     = /usr/bin/cobc
TARGET  = cobol_server

all: $(TARGET)

mysql_wrapper.o: wrapper/mysql_wrapper.c
	gcc -c wrapper/mysql_wrapper.c -o mysql_wrapper.o `mysql_config --cflags`

$(TARGET): cobol_server.cob mysql_wrapper.o
	$(COBC) -x -free -O2 $(TARGET).cob  mysql_wrapper.o `mysql_config --libs` -lmicrohttpd -o cobol_server
clean:
	rm -f *.o $(TARGET) 
