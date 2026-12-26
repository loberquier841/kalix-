package fr.tena.tena_budget

import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity

// FlutterFragmentActivity (et non FlutterActivity) : requis par local_auth pour
// l'authentification biométrique (androidx.fragment.app.FragmentActivity).
class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // Bloque les captures d'écran et masque l'aperçu dans les applications
        // récentes : soldes et transactions ne doivent pas y apparaître.
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        super.onCreate(savedInstanceState)
    }
}
