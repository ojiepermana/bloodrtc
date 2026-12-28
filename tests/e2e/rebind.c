#include <arpa/inet.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
int main(int argc, char **argv) {
    if (argc != 3) return 1;
    for (int i = 1; i < argc; ++i) {
        int fd = socket(AF_INET, SOCK_DGRAM, 0);
        int port = atoi(argv[i]);
        struct sockaddr_in addr = {.sin_len = sizeof addr, .sin_family = AF_INET, .sin_port = htons(port)};
        if (port <= 0 || port > 65535 || fd < 0 || bind(fd, (struct sockaddr *)&addr, sizeof addr)) {
            perror("rebind");
            return 1;
        }
        printf("Rebound UDP %d\n", port);
    }
}
