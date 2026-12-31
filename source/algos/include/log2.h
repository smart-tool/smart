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

/* LOG2(x): the position of the highest set bit of the 32-bit value x,
   -1 for 0. */
#if defined(__GNUC__)
#define LOG2(x) ((x) ? 31 - __builtin_clz(x) : -1)
#else
static int smart_log2(unsigned int x) {
  int r = -1;
  while (x) {
    x >>= 1;
    r++;
  }
  return r;
}
#define LOG2(x) smart_log2(x)
#endif
