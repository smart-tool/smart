/*
 * SMART: string matching algorithms research tool.
 * Copyright (C) 2012  Simone Faro and Thierry Lecroq
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <http://www.gnu.org/licenses/>
 *
 * contact the authors at: faro@dmi.unict.it, thierry.lecroq@univ-rouen.fr
 * download the tool at:  https://github.com/rurban/smart/
 */

#include "algorithms.h"
#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include <dirent.h>
#include <ctype.h>

#include "algos/include/define.h"
#include "algos/include/shmids.h"

// strncat helper
#define SZNCAT(x) sizeof(x) - strlen(x) - 1
#define SZNCPY(x) sizeof(x) - 1

// Where the algorithm binaries, the data/ texts and the test program
// are: in the build tree by default,
// the installed places with `make PREFIX=...`. The environment variables
// SMART_BINDIR, SMART_DATADIR and SMART_TEST override them at run time.
#ifndef BINDIR
#define BINDIR "bin"
#endif
#ifndef PKGDATADIR
#define PKGDATADIR "."
#endif
#ifndef TESTPROG
#define TESTPROG "./test"
#endif
static inline const char *smart_path(const char *env, const char *def) {
  const char *s = getenv(env);
  return s && *s ? s : def;
}
#define SMART_BINDIR smart_path("SMART_BINDIR", BINDIR)
#define SMART_DATADIR smart_path("SMART_DATADIR", PKGDATADIR)
#define SMART_TEST smart_path("SMART_TEST", TESTPROG)

int string2decimal(char *s) {
  int i;
  int decimal;
  int len = strlen(s);
  decimal = 0;
  for (i = 0; i < len; i++) {
    decimal = (decimal * 10) + (s[i] - '0');
  }
  return decimal;
}

void to_hex(unsigned char c, unsigned char *str) {
    static const char hex_digits[] = "0123456789abcdef";
    str[0] = '\\';
    str[1] = 'x';
    str[2] = hex_digits[(c >> 4) & 0xF];  // Get the high nibble (4 most significant bits)
    str[3] = hex_digits[c & 0xF];         // Get the low nibble (4 least significant bits)
    str[4] = '\0';
}

ATTRIBUTE_MALLOC
char *printable(const char *s, int n, int *is_printable) {
  /* worst case: every byte becomes a 4-char "\xNN" escape, plus NUL */
  unsigned sz = ((unsigned)n * 4) + 1;
  char *ret = calloc(sz, 1);
  *is_printable = 1;
  unsigned pos = 0;
  for (int i = 0; i < n; i++) {
    unsigned char c = (unsigned char)s[i];
    if (!isgraph(c) || c == '\'' || c == ' ' || c == '"') {
      unsigned char hex[5];
      to_hex(c, hex);
      *is_printable = 0;
      memcpy(ret + pos, hex, 4);
      pos += 4;
    } else {
      ret[pos++] = (char)c;
    }
  }
  ret[pos] = '\0';
  return ret;
}

/* returns 1 if s is an integer number. 0 otherwise */
int isInt(char *s) {
  unsigned int i;
  for (i = 0; i < strlen(s); i++)
    if (s[i] < '0' || s[i] > '9')
      return 0;
  return 1;
}

ATTRIBUTE_MALLOC
char *str2lower(const char *s) {
  if (!s)
    return NULL;
  int n = strlen(s) - 1;
  char *ret = calloc(n + 2, 1);
  if (!ret)
    return NULL;
  while (n >= 0) {
    if (s[n] >= 'A' && s[n] <= 'Z')
      ret[n] = s[n] - 'A' + 'a';
    else
      ret[n] = s[n];
    n--;
  }
  return ret;
}

ATTRIBUTE_MALLOC
char *str2upper(const char *s) {
  if (!s)
    return NULL;
  int n = strlen(s) - 1;
  char *ret = calloc(n + 2, 1);
  if (!ret)
    return NULL;
  while (n >= 0) {
    if (s[n] >= 'a' && s[n] <= 'z')
      ret[n] = s[n] - 'a' + 'A';
    else
      ret[n] = s[n];
    n--;
  }
  return ret;
}

// and readable
int file_exists(const char* f) {
  FILE *fp = fopen(f, "r");
  if (!fp)
    return 0;
  fclose(fp);
  return 1;
}

int search_ALGO(const char *ALGO_NAME[], char *algo) {
  if (!algo)
    return -1;
  unsigned int i;
  char *low = str2lower(algo);
  for (i = 0; i < NumAlgo; i++)
    if (ALGO_NAME[i] && !strcmp(ALGO_NAME[i], algo)) {
      free(low);
      return i;
    }
  free(low);
  return -1;
}

void getAlgo(const char *ALGO_NAME[], int EXECUTE[]) {
  if (!EXECUTE)
    return;
  DIR *d;
  struct dirent *dir;

  for (unsigned i = 0; i < NumAlgo; i++) {
    EXECUTE[i] = ALGOS[i].execute;
    ALGO_NAME[i] = ALGOS[i].name;
    ALGO_DESCRIPTION[i] = ALGOS[i].desc;
  }
  // cross-check against existing algos:
  char algo[50];
  d = opendir("source/algos");
  if (d) {
    while ((dir = readdir(d)) != NULL) {
      strcpy(algo, dir->d_name);
      int len = strlen(algo);
      if (algo[len - 1] == 'c' && algo[len - 2] == '.') {
        algo[len - 2] = '\0';
        if (algo[0] == '.' && algo[1] == '#') // skip temp. emacs buffers
          continue;
        int id = search_ALGO(ALGO_NAME, algo);
        if (id == -1) {
          printf("WARNING %s.c exists, but is missing in algorithms.h\n", algo);
          /* add the missing algos:
          FILE *f = fopen("source/algorithms.h", "a");
          fseek(f, 0, SEEK_END);
          char *upname = str2upper(algo);
          fprintf(f, "   [_%s] = {_%s, 1, \"%s\", \"\", 0, 0},\n", upname, upname, algo);
          free(upname);
          fclose(f);
          */
        } else if (ALGOS[id].missing)
          printf(
              "WARNING %s.c exists, but has a missing flag in algorithms.h\n",
              algo);
      }
    }
  }
  closedir(d);

  // set temp. EXECUTE flags
  FILE *fp = fopen("algorithms.lst", "r");
  if (!fp) {
    fp = fopen("source/algorithms.lst", "r"); // moved
    if (!fp)
      return;
  }
  int c;
  int execute;
  int i = 0;
  while ((c = getc(fp)) != EOF) {
    if (c == '#') {
      execute = (getc(fp) - '0');
      getc(fp);
      getc(fp);
      char n[20];
      unsigned int j = 0;
      while ((c = getc(fp)) != ' ' && c != EOF && c != '\n') {
        if (j < sizeof(n) - 1)
          n[j++] = c;
      }
      n[j] = '\0';
      i = search_ALGO(ALGO_NAME, n);
      if (i >= 0 && i < (int)NumAlgo && !strcmp(ALGOS[i].name, n))
        EXECUTE[i] = execute;
    }
  }
  fclose(fp);
}

#define SPLITCHAR ':'
int split_filelist(char *filename, char list_of_filenames[NumSetting][50]) {
  int i, j, k;
  i = j = k = 0;
  int m = strlen(filename);
  while (i < m) {
    while (i < m && filename[i] != SPLITCHAR) {
      list_of_filenames[k][j++] = filename[i];
      i++;
    }
    list_of_filenames[k][j] = '\0';
    if (i < m && filename[i] == SPLITCHAR) {
      k++;
      j = 0;
      i++;
    }
  }
  return (k + 1);
}

static int u8_cmp(const void *a, const void *b) {
  return *(uint8_t *)a < *(uint8_t *)b   ? -1
         : *(uint8_t *)a > *(uint8_t *)b ? 1
                                         : 0;
}

// display the frequency of characters and the dimension of the alphabet
void textStats(unsigned char *T, int n, int FREQ[SIGMA]) {
  int j;
  int nalpha = 0;
  int maxcode = 0;
  int mincode = 255;
  int maxfreq = 0;
  int median = 0;
  unsigned char *sorted;
  if (n < 1)
    return;
  for (j = 0; j < SIGMA; j++)
    FREQ[j] = 0;
  for (j = 0; j < n; j++) {
    unsigned char c = T[j];
    if (FREQ[c] == 0)
      nalpha++;
    FREQ[c]++;
    if (maxcode < c)
      maxcode = c;
    if (mincode > c)
      mincode = c;
  }
  for (j = 0; j < SIGMA; j++)
    if (maxfreq < FREQ[j])
      maxfreq = j;
  median = (n % 2) ? (n + 1) / 2 : n / 2;
  sorted = malloc(n);
  if (!sorted)
    return;
  memcpy(sorted, T, n);
  qsort(sorted, n, 1, u8_cmp);
  printf("\t%d characters [%d-%d], median: %d, alpha: %d, highest freq: %d\n",
         n, mincode, maxcode,
         n % 2 ? sorted[median] : (sorted[median] + sorted[(n + 2) / 2]) / 2,
         nalpha, maxfreq);
  //printf("\n\tText of %d chars : %s\n", n, T);
  //printf("\tPattern of %d chars : %s, alpha = %d\n", m, simplePattern, alpha);
  free(sorted);
}

int getText(unsigned char *T, char *path, int FREQ[SIGMA], int TSIZE, int verbose) {
  // obtains the input text
  int j, i = 0;
  char indexfilename[512];
  strncpy(indexfilename, path, SZNCPY(indexfilename));
  strncat(indexfilename, "/index.txt", SZNCAT(indexfilename));
  FILE *index;
  if ((index = fopen(indexfilename, "r"))) {
    char c;
    while (i < TSIZE && (c = getc(index)) != EOF) {
      if (c == '#') {
        char filename[512];
        strncpy(filename, path, SZNCPY(filename));
        j = strlen(filename);
        filename[j++] = '/';
        while ((c = getc(index)) != '#')
          filename[j++] = c;
        filename[j] = '\0';
        if (verbose)
          printf("\tLoading the file %s\n", filename);
        FILE *input;
        if ((input = fopen(filename, "r"))) {
          int d;
          while (i < TSIZE && (d = getc(input)) != EOF)
            T[i++] = d;
          fclose(input);
        } else
          printf("\tError in loading text file %s\n", filename);
      }
    }
    fclose(index);
  } else
    printf("\tError in loading text buffer. No index file exists.\n");
  T[i] = '\0';
  // compute the frequency of characters and the dimension of the alphabet
  textStats(T, i, FREQ);
  return i;
}

void setOfRandomPatterns(unsigned char **setP, int m, unsigned char *T, int n,
                         int numpatt, unsigned char *simplePattern) {
  int i, j, k;
  for (i = 0; i < numpatt; i++) {
    if (strcmp((char *)simplePattern, ""))
      //NOLINTNEXTLINE(clang-analyzer-security.insecureAPI.strcpy)
      strcpy((char *)setP[i], (char *)simplePattern);
    else {
      // TODO find a T range of size m with a wanted alpha
      k = rand() % (n - m); // pos between 0 and n-m
      for (j = 0; j < m; j++)
        setP[i][j] = T[k + j]; // creates the pattern
      setP[i][j] = '\0';
    }
  }
}
