import { NextResponse } from 'next/server';
import type { NextRequest } from 'next/server';

export function proxy(request: NextRequest) {
  // Extract token from cookies
  const token = request.cookies.get('token')?.value;

  // Let unauthenticated users access the login page
  if (request.nextUrl.pathname === '/login') {
    if (token) {
      // If already logged in, no need to see login page again
      return NextResponse.redirect(new URL('/', request.url));
    }
    return NextResponse.next();
  }

  // If no token exists and they are trying to access protected routes, redirect to login
  if (!token) {
    return NextResponse.redirect(new URL('/login', request.url));
  }

  // Otherwise, allow the request to proceed (Authorization Header mapping happens in api client using the same cookie)
  return NextResponse.next();
}

// Config maps which routes this middleware applies to.
export const config = {
  matcher: [
    /*
     * Match all request paths except for the ones starting with:
     * - api (API routes)
     * - _next/static (static files)
     * - _next/image (image optimization files)
     * - favicon.ico (favicon file)
     */
    '/((?!api|_next/static|_next/image|favicon.ico).*)',
  ],
};
