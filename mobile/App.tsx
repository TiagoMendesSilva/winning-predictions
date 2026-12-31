import { useFonts } from 'expo-font';

import {
  Cinzel_400Regular,
  Cinzel_600SemiBold,
  Cinzel_700Bold
} from '@expo-google-fonts/cinzel';
import { Montserrat_500Medium } from '@expo-google-fonts/montserrat';
/*
import { StatusBar } from 'expo-status-bar';
import { StyleSheet, Text, View } from 'react-native';

import LoginScreen from './src/screens/LoginScreen'
*/

import { SafeAreaProvider } from 'react-native-safe-area-context';

import AppNavigator from './src/navigation/AppNavigator';
import { AuthProvider } from './src/context/AuthContext';

export default function App() {

   const [fontsLoaded] = useFonts({
    Cinzel_400Regular,
    Cinzel_600SemiBold,
    Cinzel_700Bold,
    Montserrat_500Medium,
  });

  if (!fontsLoaded) {
    return null;
  }
  
  return (
     <SafeAreaProvider>
        <AuthProvider>
          <AppNavigator />
        </AuthProvider>
    </SafeAreaProvider>
  );
}
/*
const styles = StyleSheet.create({
  container: {
    flex: 1,
    backgroundColor: '#fff',
    alignItems: 'center',
    justifyContent: 'center',
  },
});
*/
