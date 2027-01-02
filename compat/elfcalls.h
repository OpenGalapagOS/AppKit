// SPDX-License-Identifier: Apache-2.0
//
// In Darling the libraries under this code are the host's, and this header says how to call them. Here they
// are built for the system itself, so a function is called as it stands.
#ifndef ELFCALLS_H
#define ELFCALLS_H

#define ELFCALLS_STRIP(function) (function)
#define ELFCALL(object, member) ((object)->member)
// what such a library has allocated is for the usual free()
#define ELFCALLS_ONE_LIBC 1

#endif
