#include <stdio.h>
#include <string.h>
#include <unistd.h>

int main(int argc, char **argv) {
    if (argc != 2 || strcmp(argv[1], "--version")) return 64;
    const char *name = strrchr(argv[0], '/');
    name = name ? name + 1 : argv[0];
    if (!strcmp(name, "slow")) sleep(15);
    if (!strcmp(name, "failure")) {
        puts("fixture stdout");
        fputs("fixture stderr\n", stderr);
        return 23;
    }
    puts("wine-0.0.0 (Amphora ARM64 fixture)");
    return 0;
}
