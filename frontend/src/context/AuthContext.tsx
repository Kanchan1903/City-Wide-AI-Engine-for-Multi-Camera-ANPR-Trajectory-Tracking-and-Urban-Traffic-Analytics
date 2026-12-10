import React, { createContext, useContext, useState } from 'react';

interface User {
 username: string;
 role: string;
}

interface AuthContextType {
 user: User | null;
 token: string | null;
 login: (token: string, user: User) => void;
 logout: () => void;
 isAuthenticated: boolean;
}

const AuthContext = createContext<AuthContextType | undefined>(undefined);

function getInitialUser(): User | null {
 try {
  const storedUser = localStorage.getItem('user');
  return storedUser ? JSON.parse(storedUser) : null;
 } catch {
  return null;
 }
}

export const AuthProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
 const [token, setToken] = useState<string | null>(() => localStorage.getItem('token'));
 const [user, setUser] = useState<User | null>(getInitialUser);

 const login = (newToken: string, newUser: User) => {
  localStorage.setItem('token', newToken);
  localStorage.setItem('user', JSON.stringify(newUser));
  setToken(newToken);
  setUser(newUser);
 };

 const logout = () => {
  localStorage.removeItem('token');
  localStorage.removeItem('user');
  setToken(null);
  setUser(null);
  window.location.href = '/login';
 };

 return (
  <AuthContext.Provider
   value={{
    user,
    token,
    login,
    logout,
    isAuthenticated: !!token,
   }}
  >
   {children}
  </AuthContext.Provider>
 );
};

export const useAuth = () => {
 const context = useContext(AuthContext);
 if (context === undefined) {
  throw new Error('useAuth must be used within an AuthProvider');
 }
 return context;
};
